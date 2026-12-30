; MFSVol.s
; MFS volumes: mount, unmount, flush, get/set vol
; $0039B8-$003F04

MountVol:
        BSR.W     FSQUEUE_CLR_OFFLINE
        ST.B      ($034A).W
        MOVEQ     #-50,D0
        MOVE.W    $16(A0),D2
        BLE.S     MOUNTVOL_ERR
        MOVE.W    D2,D0
        BSR.W     FindVCBDrv
        BNE.S     MOUNTVOL_HAVEDRIVE
        MOVEQ     #-55,D0
MOUNTVOL_ERR:
        BRA.S     FSQUEUE_DONE
MOUNTVOL_HAVEDRIVE:
        BSR.W     FindDrive
        BNE.S     MOUNTVOL_ERR
        MOVEA.L   A0,A2
        MOVEQ     #94,D0
        _NewPtrSysClear
        BNE.S     MOUNTVOL_ERR
        EXG       A0,A2
        MOVE.W    D2,$48(A2)
        MOVE.W    D1,$4A(A2)
MOUNTVOL_INIT_LOOP:
        SUBQ.W    #1,D0
        MOVEM.L   D0/A2,-(SP)
        BSR.W     GetVCBRFN
        MOVEM.L   (SP)+,D0/A2
        BEQ.S     MOUNTVOL_INIT_LOOP
        MOVE.W    D0,$4E(A2)
        MOVE.L    #$20A,D0
        _NewPtrSysClear
        BNE.S     MOUNTVOL_CLEANUP
        ADDA.W    #$000A,A0
        MOVE.L    A0,$54(A2)
        MOVE.W    ($034C).W,D3
        BSR.W     HFSE_READ_VBM_BLOCK
        BNE.S     MOUNTVOL_ERR_DISP_BUF
        MOVEQ     #-57,D0
        CMPI.W    #$D2D7,(A5)
        BNE.S     MOUNTVOL_ERR_DISP_BUF
        MOVEQ     #-60,D0
        MOVE.L    $14(A5),D1
        BEQ.S     MOUNTVOL_ERR_DISP_BUF
        ANDI.W    #$01FF,D1
        BNE.S     MOUNTVOL_ERR_DISP_BUF
        MOVEQ     #31,D0
        MOVEA.L   A5,A1
        LEA       8(A2),A0
MOUNTVOL_COPY_MDB:
        MOVE.W    (A1)+,(A0)+
        DBF       D0,MOUNTVOL_COPY_MDB
        MOVE.L    ($0358).W,D0
MOUNTVOL_CHK_QUEUE:
        BEQ.S     MOUNTVOL_REGISTER
        MOVEA.L   D0,A0
        MOVE.B    $13(A0),$13(A2)
        LEA       8(A0),A1
        LEA       8(A2),A3
        MOVEQ     #15,D0
MOUNTVOL_CMP_NAME:
        CMPM.L    (A1)+,(A3)+
        BNE.S     MOUNTVOL_NEXT_VCB
        DBF       D0,MOUNTVOL_CMP_NAME
        TST.W     (A1)
        BNE.S     MOUNTVOL_NEXT_VCB
        CLR.B     ($034A).W
        MOVE.L    (A3)+,(A1)+
        MOVE.L    $54(A2),$54(A0)
        EXG       A0,A2
        _DisposPtr
        BRA.S     MOUNTVOL_REGISTER
MOUNTVOL_NEXT_VCB:
        MOVE.L    (A0),D0
        BRA.S     MOUNTVOL_CHK_QUEUE
MOUNTVOL_ERR_DISP_MDB:
        BSR.S     DISPOSE_VCB_MDB
MOUNTVOL_ERR_DISP_BUF:
        BSR.S     DISPOSE_VCB_BUF
MOUNTVOL_CLEANUP:
        TST.B     ($034A).W
        BEQ.S     MOUNTVOL_RETURN
        BSR.S     DISPOSE_VCB_VCB
MOUNTVOL_RETURN:
        BRA.W     MOUNTVOL_ERR
DISPOSE_VCB_MDB:
        MOVE.W    D0,-(SP)
        MOVEA.L   $50(A2),A0
        _DisposPtr
        BRA.S     DISPOSE_VCB_RETURN
DISPOSE_VCB_BUF:
        MOVE.W    D0,-(SP)
        MOVEA.L   $54(A2),A0
        SUBQ.W    #8,A0
        SUBQ.W    #2,A0
        _DisposPtr
        BRA.S     DISPOSE_VCB_RETURN
DISPOSE_VCB_VCB:
        MOVE.W    D0,-(SP)
        MOVEA.L   A2,A0
        _DisposPtr
DISPOSE_VCB_RETURN:
        MOVE.W    (SP)+,D0
        RTS
MOUNTVOL_REGISTER:
        MOVEQ     #3,D2
        MULU.W    $1A(A2),D2
        ADDQ.L    #1,D2
        LSR.L     #$1,D2
        MOVE.W    D2,$58(A2)
        MOVEQ     #64,D7
        MOVE.L    D2,D0
        _NewPtrSys
        BNE.S     MOUNTVOL_ERR_DISP_BUF
        MOVE.L    A0,$50(A2)
HFSE_NO:
        MOVE.W    0(A5,D7.W),(A0)+
        ADDQ.W    #2,D7
        SUBQ.W    #2,D2
        BLE.S     HFSE_NO_2
        CMPI.W    #$0200,D7
        BCS.S     HFSE_NO
        ADDQ.W    #1,D3
        BSR.W     HFSE_READ_VBM_BLOCK
        BNE.S     MOUNTVOL_ERR_DISP_MDB
        MOVEQ     #0,D7
        BRA.S     HFSE_NO
HFSE_NO_2:
        MOVEQ     #2,D3
        MOVEQ     #0,D1
HFSE_NO_CONT:
        BSR.W     LG2PHYS_NEXT_2
        BNE.S     HFSE_NO_3
        ADDQ.W    #1,D1
HFSE_NO_3:
        CMP.W     $1A(A2),D3
        BHI.S     HFSE_NO_OK
        ADDQ.W    #1,D3
        BRA.S     HFSE_NO_CONT
HFSE_NO_OK:
        MOVEQ     #-60,D0
        CMP.W     $2A(A2),D1
        BNE.W     MOUNTVOL_ERR_DISP_MDB
        MOVEQ     #0,D1
        MOVEQ     #0,D2
        MOVEQ     #0,D7
        BSR.W     FILEFILETFSETCATINFO_HFS_CONT_2_CONT
        BNE.W     MOUNTVOL_ERR_DISP_MDB
HFSE_NO_CONT_2:
        MOVEQ     #0,D0
HFSE_CONT_5:
        TST.B     0(A5,D0.W)
        BEQ.S     HFSE_OK_4
        ADDQ.W    #1,D1
        CMP.L     $12(A5,D0.W),D2
        BHI.S     HFSE_CONT_5_NEWMAX
        MOVE.L    $12(A5,D0.W),D2
HFSE_CONT_5_NEWMAX:
        LEA       $16(A5,D0.W),A3
        BSR.W     HFSE_OK_4_CONT_3
        LEA       $20(A5,D0.W),A3
        BSR.S     HFSE_OK_4_CONT_3
        BSR.W     CREATE_NEXT
        BCS.S     HFSE_CONT_5
HFSE_OK_4:
        BSR.W     FILEWRITE_NEXT
        BEQ.S     HFSE_NO_CONT_2
        CMPI.W    #$FFDF,D0
        BNE.W     MOUNTVOL_ERR_DISP_MDB
        CMP.L     $26(A2),D2
        BCS.S     HFSE_OK_4_CONT
        ADDQ.L    #1,D2
        MOVE.L    D2,$26(A2)
        ADDQ.B    #1,D7
HFSE_OK_4_CONT:
        CMP.W     $14(A2),D1
        BEQ.S     HFSE_OK_4_OK
        MOVE.W    D1,$14(A2)
        ADDQ.B    #2,D7
HFSE_OK_4_OK:
        TST.B     D7
        SNE.B     6(A2)
        LEA       ($03A4).W,A0
        MOVE.W    #8,$1A(A0)
        _Status
        TST.B     $1E(A0)
        BPL.S     HFSE_OK_4_SKIP_BSET
        BSET.B    #7,D7
HFSE_OK_4_SKIP_BSET:
        MOVE.B    D7,$13(A2)
        MOVEA.L   ($0362).W,A0
        MOVE.W    $4E(A2),$16(A0)
        TST.B     ($034A).W
        BEQ.S     HFSE_OK_4_CONT_2
        MOVEA.L   A2,A0
        LEA       ($0356).W,A1
        TST.L     2(A1)
        BNE.S     HFSE_OK_4_SKIP_DEFVCB
        MOVE.L    A2,($0352).W
HFSE_OK_4_SKIP_DEFVCB:
        JSR       Enqueue(PC)
HFSE_OK_4_CONT_2:
        MOVEQ     #0,D0
        BRA.W     MOUNTVOL_ERR
HFSE_OK_4_CONT_3:
        MOVEM.L   D2-D6,-(SP)
        MOVEQ     #0,D6
        MOVE.L    $1C(A2),D2
        MOVE.W    (A3),D3
        BEQ.S     HFSE_NO_5
HFSE_OK_4_CONT_4:
        BSR.W     LG2PHYS_NEXT_2
        MOVE.W    D5,D3
        BEQ.S     HFSE_NO_5
        ADD.L     D2,D6
        CMPI.W    #1,D3
        BNE.S     HFSE_OK_4_CONT_4
HFSE_NO_5:
        MOVE.W    (A3)+,D3
        MOVE.L    (A3)+,D4
        MOVE.L    (A3)+,D5
        CMP.L     D5,D6
        BEQ.S     HFSE_NO_5_OK
        MOVE.L    D6,-(A3)
        BNE.S     HFSE_NO_5_CONT
        CLR.W     D3
HFSE_NO_5_CONT:
        CMP.L     D6,D4
        BLS.S     HFSE_NO_5_CONT_2
        MOVE.L    D6,D4
HFSE_NO_5_CONT_2:
        MOVE.L    D4,-(A3)
        MOVE.W    D3,-(A3)
        BSET.B    #7,-2(A5)
        BSET.B    #2,D7
HFSE_NO_5_OK:
        MOVEM.L   (SP)+,D2-D6
        RTS
QueueSearch:
        MOVE.L    D2,-(SP)
        MOVE.L    2(A0),D2
QSEARCH_LOOP:
        BEQ.S     QSEARCH_NOTFOUND
        MOVEA.L   D2,A0
        CMP.W     0(A0,D1.W),D0
        BEQ.S     QSEARCH_FOUND
        MOVE.L    (A0),D2
        BRA.S     QSEARCH_LOOP
QSEARCH_FOUND:
        MOVEQ     #0,D0
QSEARCH_RET:
        MOVE.L    (SP)+,D2
        TST.W     D0
        RTS
QSEARCH_NOTFOUND:
        MOVEQ     #-1,D0
        BRA.S     QSEARCH_RET
FindDrive:
        MOVE.L    A0,-(SP)
        MOVE.W    D2,D0
        LEA       DrvQHdr,A0
        MOVEQ     #6,D1
        BSR.S     QueueSearch
        BNE.S     FINDDRIVE_FOUND
        MOVE.W    8(A0),D1
        MOVE.W    $A(A0),D0
        BEQ.S     FINDDRIVE_EMPTY
        MOVEQ     #-58,D0
FINDDRIVE_EMPTY:
        MOVEA.L   (SP)+,A0
        RTS
FINDDRIVE_FOUND:
        MOVEQ     #-56,D0
        BRA.S     FINDDRIVE_EMPTY
Eject:
        _FlushVol
        BSR.W     FSQUEUE_SETUP
        BSR.W     DTRMV3
        BEQ.S     FINDDRIVE_CONT_2
        MOVE.W    $16(A0),D2
        BSR.S     FindDrive
        BEQ.S     EJECT_NO_3
FINDDRIVE_NO_2:
        BRA.W     FSQUEUE_DONE
FINDDRIVE_CONT_2:
        BSR.W     HFSE_NO_9_CONT_3
        BNE.S     FINDDRIVE_NO_2
        LEA       $48(A2),A1
        MOVE.W    (A1),D2
        BEQ.S     FINDDRIVE_NO_2
        CLR.W     (A1)+
        MOVE.W    (A1),D1
        MOVE.W    D2,(A1)+
        ADDQ.W    #4,A1
        BSR.W     DISPOSE_VCB_MDB
        CLR.L     (A1)+
        BSR.W     DISPOSE_VCB_BUF
        CLR.L     (A1)
EJECT_NO_3:
        LEA       ($03A4).W,A0
        LEA       $16(A0),A1
        MOVE.W    D2,(A1)+
        MOVE.W    D1,(A1)+
        MOVE.W    #7,(A1)
        LEA       FSQUEUE_DONE(PC),A1
        MOVE.L    A1,$C(A0)
        DC.W      $A404                   ; A-line trap
        RTS
UnmountVol:
        BSR.W     FSQUEUE_CLR_OFFLINE
        CLR.B     ($0346).W
        BRA.S     EJECT_NO_3_CONT
FlushVol:
        BSR.W     FSQUEUE_SETUP
        ST.B      ($0346).W
EJECT_NO_3_CONT:
        BSR.W     DTRMV3
        BNE.S     EJECT_NO_3_CONT_2
        BSR.W     HFSE_NO_9_CONT_3
        BNE.S     EJECT_NO_3_CONT_2
        BSR.W     SETVOLINFO_HFS_CONT_3_CONT
UNMOUNTVOL_CONT_2:
        TST.L     0(A1,D1.W)
        BEQ.S     EJECT_NO_3_NO
        CMPA.L    $14(A1,D1.W),A2
        BNE.S     EJECT_NO_3_NO
        BSR.W     FILECLOSE_NO_3
EJECT_NO_3_CONT_2:
        BNE.S     HFSE_LOOP_NO
EJECT_NO_3_NO:
        BSR.W     HFSE_NEXT
        BCS.S     UNMOUNTVOL_CONT_2
        TST.W     $48(A2)
        BEQ.S     HFSE_NO_9
        MOVEA.L   $54(A2),A5
        MOVE.W    -2(A5),D3
        BCLR.B    #$0F,D3
        BEQ.S     EJECT_NO_3_CONT_3
        BSR.W     FILEOPEN_CONT_6_CONT_CONT_3
        BNE.S     HFSE_LOOP_NO
EJECT_NO_3_CONT_3:
        TST.W     6(A2)
        BPL.S     HFSE_NO_9
        MOVE.W    ($034C).W,D3
        CLR.L     -$A(A5)
        CLR.L     -6(A5)
        MOVEQ     #31,D0
        MOVEA.L   A5,A1
        LEA       8(A2),A0
        MOVE.L    Time,$E(A2)
HFSE_LOOP:
        MOVE.W    (A0)+,(A1)+
        DBF       D0,HFSE_LOOP
        MOVEA.L   $50(A2),A0
        MOVE.W    $58(A2),D2
        MOVEQ     #64,D7
HFSE_LOOP_CONT:
        MOVE.W    (A0)+,0(A5,D7.W)
        ADDQ.W    #2,D7
        SUBQ.W    #2,D2
        BLE.S     HFSE_LOOP_CONT_2
        CMPI.W    #$0200,D7
        BCS.S     HFSE_LOOP_CONT
        BSR.W     FILEOPEN_CONT_6_CONT_CONT_3
        BNE.S     HFSE_LOOP_NO
        ADDQ.W    #1,D3
        CLR.L     D7
        BRA.S     HFSE_LOOP_CONT
HFSE_LOOP_NO:
        BRA.W     FSQUEUE_DONE
HFSE_LOOP_CONT_2:
        CMPI.W    #$0200,D7
        BCS.S     HFSE_LOOP_CONT_3
        CLR.W     0(A5,D7.W)
        ADDQ.W    #2,D7
        BRA.S     HFSE_LOOP_CONT_2
HFSE_LOOP_CONT_3:
        BSR.W     FILEOPEN_CONT_6_CONT_CONT_3
        BNE.S     HFSE_LOOP_NO
HFSE_NO_9:
        CLR.B     6(A2)
        TST.B     ($0346).W
        BNE.S     HFSE_NO_9_CONT_2
        TST.W     $48(A2)
        BEQ.S     BMCHK_NO
        BSR.W     DISPOSE_VCB_MDB
        BSR.W     DISPOSE_VCB_BUF
BMCHK_NO:
        MOVEA.L   A2,A0
        LEA       ($0356).W,A1
        JSR       Dequeue(PC)
        CMPA.L    ($0352).W,A2
        BNE.S     HFSE_NO_9_CONT
        CLR.L     ($0352).W
HFSE_NO_9_CONT:
        _DisposPtr
HFSE_NO_9_CONT_2:
        MOVEQ     #0,D0
        BRA.S     HFSE_LOOP_NO
HFSE_NO_9_CONT_3:
        MOVE.W    $4C(A2),D0
        BEQ.S     HFSE_NO_9_CONT_4
        MOVEQ     #-58,D0
HFSE_NO_9_CONT_4:
        RTS
GetVCBRFN:
        MOVEM.L   D1/A0,-(SP)
        MOVEQ     #78,D1
        BRA.S     GETVCBRFN_SCAN
FindVCBDrv:
        MOVEM.L   D1/A0,-(SP)
        MOVEQ     #72,D1
GETVCBRFN_SCAN:
        LEA       ($0356).W,A0
        BSR.W     QueueSearch
        BNE.S     GETVCBRFN_NSVERR
        MOVEA.L   A0,A2
GETVCBRFN_RET:
        MOVEM.L   (SP)+,D1/A0
        RTS
GETVCBRFN_NSVERR:
        MOVEQ     #-35,D0
        BRA.S     GETVCBRFN_RET
DTRMV3:
        TST.L     $12(A0)
        BNE.S     DTRMV1_NO_4
DTRMV1:
        MOVE.W    $16(A0),D0
        BEQ.S     DTRMV1_EMPTY
        BMI.S     DTRMV1_CONT
        BSR.S     FindVCBDrv
DTRMV1_CONT_2:
        BNE.S     DTRMV1_FOUND
        MOVE.L    A2,($03EE).W
        TST.W     D0
DTRMV1_FOUND:
        RTS
DTRMV1_CONT:
        BSR.S     GetVCBRFN
        BRA.S     DTRMV1_CONT_2
DTRMV1_EMPTY:
        MOVE.L    ($0352).W,D0
        BEQ.S     DTRMV1_NO
        MOVEA.L   D0,A2
        MOVEQ     #0,D0
        BRA.S     DTRMV1_CONT_2
DTRMV1_NO:
        MOVEQ     #-50,D0
        RTS
DTRMV1_NO_4:
        MOVE.L    $12(A0),D2
DTRMV1_CONT_7:
        MOVEM.L   D4-D6/A0-A1/A3/A6,-(SP)
        BEQ.S     DTRMV1_EMPTY_2
        MOVEA.L   D2,A4
        MOVEQ     #0,D2
        MOVE.B    (A4)+,D2
        MOVE.L    D2,D3
        BEQ.S     DTRMV1_EMPTY_2
DTRMV1_NO_5:
        MOVE.B    -1(A4,D3.W),D4
        CMPI.B    #$3A,D4
        BEQ.S     DTRMV1_FOUND_3
        SUBQ.W    #1,D3
        BNE.S     DTRMV1_NO_5
        BSR.S     DTRMV1
DTRMV1_CONT_8:
        MOVEM.L   (SP)+,D4-D6/A0-A1/A3/A6
        TST.W     D0
        RTS
DTRMV1_EMPTY_2:
        MOVEQ     #-37,D0
        BRA.S     DTRMV1_CONT_8
DTRMV1_FOUND_3:
        SUB.L     D3,D2
        MOVEA.L   A4,A1
        ADDA.L    D3,A4
        SUBQ.W    #1,D3
        MOVE.L    ($0358).W,D0
DTRMV1_CONT_9:
        BEQ.S     DTRMV1_CONT_10
        MOVEA.L   D0,A2
        LEA       $2C(A2),A0
        MOVEQ     #0,D0
        MOVE.B    (A0)+,D0
        SWAP      D0
        MOVE.W    D3,D0
        _CmpString
        BNE.S     DTRMV1_FOUND_5
        MOVE.L    A2,($03EE).W
        BRA.S     DTRMV1_CONT_8
DTRMV1_FOUND_5:
        MOVE.L    (A2),D0
        BNE.S     DTRMV1_CONT_9
DTRMV1_CONT_10:
        MOVEQ     #-35,D0
        BRA.S     DTRMV1_CONT_8
SetVol:
        BSR.W     FSQUEUE_SETUP
        BSR.W     DTRMV3
        BNE.S     SETVOL_ERR
        MOVE.L    A2,($0352).W
SETVOL_ERR:
        BRA.W     FSQUEUE_DONE
GetVol:
        BSR.W     FSQUEUE_SETUP
        MOVE.L    ($0352).W,D1
        BEQ.S     GETVOL_NO
        MOVEA.L   D1,A2
        BSR.S     GETVOL_CONT_2
GETVOL_CONT:
        BRA.W     FSQUEUE_DONE
GETVOL_NO:
        MOVEQ     #-35,D0
        BRA.S     GETVOL_CONT
GETVOL_CONT_2:
        MOVE.W    $4E(A2),$16(A0)
        LEA       $2C(A2),A2
        MOVE.L    $12(A0),D0
        BEQ.S     GETVOL_SKIP
        MOVEA.L   D0,A1
        MOVE.B    (A2),D0
GETVOL_LOOP:
        MOVE.B    (A2)+,(A1)+
        SUBQ.B    #1,D0
        BCC.S     GETVOL_LOOP
GETVOL_SKIP:
        MOVEQ     #0,D0
        RTS
GetVolInfo:
        BSR.W     FSQUEUE_SETUP
        MOVE.W    $1C(A0),D2
        BGT.S     GETVOLINFO_CONT_2
        BEQ.S     GETVOLINFO_EMPTY
        BSR.W     DTRMV3
        BRA.S     GETVOLINFO_CONT
GETVOLINFO_EMPTY:
        BSR.W     DTRMV1
GETVOLINFO_CONT:
        BNE.S     HFSE_CONT_13_CONT
        BRA.S     GETVOLINFO_EXIT
GETVOLINFO_CONT_2:
        MOVE.L    ($0358).W,D1
GETVOLINFO_CONT_3:
        BEQ.S     GETVOL_NO
        SUBQ.W    #1,D2
        MOVEA.L   D1,A2
        BEQ.S     GETVOLINFO_EXIT
        MOVE.L    (A2),D1
        BRA.S     GETVOLINFO_CONT_3
GETVOLINFO_EXIT:
        BSET.B    #6,$13(A2)
        BSR.S     SETVOLINFO_HFS_CONT_3_CONT
HFSE_CONT_13:
        CMPA.L    $14(A1,D1.W),A2
        BEQ.S     HFSE_CONT_13_OK
        BSR.S     HFSE_NEXT
        BCS.S     HFSE_CONT_13
        BCLR.B    #6,$13(A2)
HFSE_CONT_13_OK:
        MOVEQ     #32,D0
HFSE_CONT_13_OK_2:
        MOVE.W    $A(A2,D0.W),$1E(A0,D0.W)
        SUBQ.W    #2,D0
        BPL.S     HFSE_CONT_13_OK_2
        BSR.S     GETVOL_CONT_2
HFSE_CONT_13_CONT:
        BRA.W     FSQUEUE_DONE
SETVOLINFO_HFS_CONT_3:
        MOVEQ     #-46,D0
        TST.W     $12(A2)
        BMI.S     SETVOLINFO_HFS_CONT_3_OK
        MOVEQ     #-44,D0
        TST.B     $13(A2)
        BMI.S     SETVOLINFO_HFS_CONT_3_OK
        MOVEQ     #0,D0
SETVOLINFO_HFS_CONT_3_OK:
        RTS
SETVOLINFO_HFS_CONT_3_CONT:
        MOVEA.L   ($034E).W,A1
        MOVEQ     #2,D1
        RTS
HFSE_NEXT:
        ADDI.W    #$001E,D1
        CMP.W     (A1),D1
        RTS
HFSE_NEXT_CONT:
        BSR.S     SETVOLINFO_HFS_CONT_3_CONT
HFSE_NEXT_CONT_2:
        CMP.L     0(A1,D1.W),D2
        BNE.S     HFSE_ERR_9
        CMPA.L    $14(A1,D1.W),A2
        BEQ.S     HFSE_NEXT_MATCH
HFSE_ERR_9:
        BSR.S     HFSE_NEXT
        BCS.S     HFSE_NEXT_CONT_2
        MOVE.W    #0,CCR
HFSE_NEXT_MATCH:
        RTS
