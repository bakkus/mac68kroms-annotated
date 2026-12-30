; MFSIO.s
; MFS file I/O: open, close, read, write, allocate
; $00448C-$004B44

GetFPos:
        CLR.B     $2D(A0)
SetFPos:
        CLR.L     $24(A0)
L_mFileRead:
        BSR.W     FSQUEUE_SETUP
        BSR.W     RFNCall
        BNE.W     L_MFILEREAD_EXIT_3
        BSR.S     SEEK
        BNE.W     L_MFILEREAD_EXIT_2
        NEG.L     D2
        BMI.W     L_MFILEREAD_CONT_2
        CMP.L     D2,D7
        BLE.S     L_MFILEREAD_CONT
        MOVE.L    D2,D7
L_MFILEREAD_CONT:
        TST.L     D7
        BEQ.S     L_MFILEREAD_DONE
        MOVE.W    $2C(A0),D2
        LSR.W     #8,D2
        BCS.W     L_MFILEREAD_CONT_3
        MOVE.W    D5,D2
        ANDI.W    #$01FF,D2
        BEQ.S     RDPART_CONT
RDPART:
        BSR.W     HFSE_RDFILEBLK
        BNE.S     L_MFILEREAD_EXIT
        BTST.B    #6,$2D(A0)
        SNE.B     D0
        BSR.W     DOPART
        BNE.S     L_MFILEREAD_EXIT
RDPART_CONT:
        MOVE.L    D7,D4
        BEQ.S     L_MFILEREAD_DONE
        CMPI.L    #$200,D4
        BCS.S     RDPART
        ANDI.W    #$FE00,D4
        BSR.W     LG2PHYS_NO
        MOVE.W    D3,D4
        BSR.W     FS_CUR_BUF_BLOCK
        BPL.S     RDPART_CONT_2
        CMP.W     D4,D3
        BCS.S     RDPART_CONT_2
        CMP.W     D0,D3
        BCC.S     RDPART_CONT_2
        MOVE.L    D6,($03DE).W
        BSR.W     FILEOPEN_CONT_6_CONT_CONT_4
        BNE.S     L_MFILEREAD_EXIT
        MOVE.L    ($03DE).W,D6
RDPART_CONT_2:
        MOVE.W    D4,D3
        MOVEA.L   $20(A0),A5
        ADDA.L    $28(A0),A5
        BSR.W     FILEOPEN_CONT_6_CONT_CONT
        BNE.S     L_MFILEREAD_EXIT
        BSR.W     FILEWRITE_CONT_2
        BRA.S     RDPART_CONT
L_MFILEREAD_DONE:
        MOVEQ     #0,D0
L_MFILEREAD_EXIT:
        TST.W     D0
        BNE.S     L_MFILEREAD_EXIT_2
        MOVE.L    $28(A0),D2
        CMP.L     $24(A0),D2
        BEQ.S     L_MFILEREAD_EXIT_2
L_MFILEREAD_CONT_2:
        MOVEQ     #-39,D0
L_MFILEREAD_EXIT_2:
        MOVE.L    D5,$10(A1,D1.W)
        MOVE.L    D5,$2E(A0)
L_MFILEREAD_EXIT_3:
        BRA.W     FSQUEUE_DONE
L_MFILEREAD_CONT_3:
        BSR.W     HFSE_RDFILEBLK
        BNE.S     L_MFILEREAD_EXIT
        MOVE.L    D5,D2
        ANDI.W    #$01FF,D2
        MOVEA.L   $20(A0),A3
        MOVE.L    $28(A0),D4
L_MFILEREAD_LOOP:
        MOVE.B    0(A5,D2.W),D0
        MOVE.B    D0,0(A3,D4.L)
        ADDQ.L    #1,$28(A0)
        ADDQ.L    #1,D4
        ADDQ.W    #1,D2
        ADDQ.L    #1,D5
        CMP.B     $2C(A0),D0
        BNE.S     L_MFILEREAD_NO_2
        MOVEQ     #0,D0
        BRA.S     L_MFILEREAD_EXIT_2
L_MFILEREAD_NO_2:
        SUBQ.L    #1,D7
        BEQ.S     L_MFILEREAD_DONE
        CMP.W     D6,D2
        BCS.S     L_MFILEREAD_LOOP
        BRA.S     L_MFILEREAD_CONT_3
L_MFILEREAD_LOOP_NO_CONT:
        MOVE.L    $18(A1,D1.W),-(SP)
        BNE.S     HFSE_GETBUF_A5_RET
        MOVE.L    $54(A2),(SP)
HFSE_GETBUF_A5_RET:
        MOVEA.L   (SP)+,A5
        RTS
HFSE_RDFILEBLK:
        MOVEQ     #1,D4
        BSR.W     LG2PHYS_NO
        BSR.S     L_MFILEREAD_LOOP_NO_CONT
        BRA.S     HFSE_RDFILEBLK_CONT
HFSE_READ_VBM_BLOCK:
        MOVEA.L   $54(A2),A5
HFSE_RDFILEBLK_CONT:
        MOVEQ     #2,D6
        ASL.L     #$8,D6
        MOVEA.L   (SP)+,A6
        BSR.W     FILEOPEN_CONT_6_CONT_CONT_2_CONT_CONT
        BSR.W     SRCHNODE_GT_CONT_CONT_2
        CMP.W     D0,D3
        BNE.S     L_MFILEREAD_LOOP_NO_CONT_5
        MOVEQ     #0,D0
L_MFILEREAD_LOOP_NO_CONT_2:
        BSR.S     FILEOPEN_CONT_6_CONT_CONT_2_CONT
L_MFILEREAD_LOOP_NO_CONT_3:
        TST.W     D0
        BEQ.S     L_MFILEREAD_LOOP_NO_CONT_4
        MOVEQ     #-36,D0
L_MFILEREAD_LOOP_NO_CONT_4:
        JMP       (A6)
L_MFILEREAD_LOOP_NO_CONT_5:
        BCLR.B    #7,-2(A5)
        BEQ.S     L_MFILEREAD_LOOP_NO_CONT_7
        MOVE.W    D0,D3
        LEA       L_MFILEREAD_LOOP_NO_CONT_6(PC),A1
        BSR.S     FILEOPEN_CONT_6_CONT_CONT_2_CONT_CONT_2
        MOVEM.L   -$A(A5),D0-D1
        MOVEM.L   D0-D1,BufTgFNum
        DC.W      $A403                   ; A-line trap
        RTS
L_MFILEREAD_LOOP_NO_CONT_6:
        BSR.S     FILEOPEN_CONT_6_CONT_CONT_2_CONT
        BNE.S     L_MFILEREAD_LOOP_NO_CONT_3
L_MFILEREAD_LOOP_NO_CONT_7:
        LEA       ($03A4).W,A0
        LEA       FILEOPEN_CONT_6(PC),A1
        BSR.S     FILEOPEN_CONT_6_CONT_CONT_2_CONT_CONT_2
        DC.W      $A402                   ; A-line trap
        RTS
FILEOPEN_CONT_6:
        BSR.S     FILEOPEN_CONT_6_CONT_CONT_2_CONT
        BEQ.S     FILEOPEN_CONT_6_CONT
        MOVEQ     #0,D3
FILEOPEN_CONT_6_CONT:
        MOVE.W    D3,-2(A5)
        MOVE.L    BufTgFNum,-$A(A5)
        MOVE.L    BufTgFFlg,-6(A5)
        BRA.S     L_MFILEREAD_LOOP_NO_CONT_3
FILEOPEN_CONT_6_CONT_CONT:
        MOVEA.L   (SP)+,A6
        MOVE.B    $2D(A0),D0
        BSR.S     FILEOPEN_CONT_6_CONT_CONT_2_CONT_CONT
        LSL.B     #1,D0
        BPL.S     FILEOPEN_CONT_6_CONT_CONT_2
        BSET.B    #6,$2D(A0)
FILEOPEN_CONT_6_CONT_CONT_2:
        LEA       L_MFILEREAD_LOOP_NO_CONT_2(PC),A1
        BSR.S     FILEOPEN_CONT_6_CONT_CONT_2_CONT_CONT_2
        DC.W      $A402                   ; A-line trap
        RTS
FILEOPEN_CONT_6_CONT_CONT_2_CONT:
        MOVEM.L   ($036A).W,D1-D7/A0-A6
        RTS
FILEOPEN_CONT_6_CONT_CONT_2_CONT_CONT:
        MOVEM.L   D1-D7/A0-A6,($036A).W
        LEA       ($03A4).W,A0
        MOVE.W    $4A(A2),$18(A0)
        MOVE.L    A5,$20(A0)
        MOVE.L    D6,$24(A0)
        MOVE.W    #1,$2C(A0)
        RTS
FILEOPEN_CONT_6_CONT_CONT_2_CONT_CONT_2:
        MOVE.L    A1,$C(A0)
        MOVEQ     #0,D6
        MOVE.W    D3,D6
        ASL.L     #$1,D6
        ASL.L     #$8,D6
        MOVE.L    D6,$2E(A0)
        MOVE.W    $48(A2),$16(A0)
        RTS
FILEOPEN_CONT_6_CONT_CONT_3:
        MOVEA.L   $54(A2),A5
FILEOPEN_CONT_6_CONT_CONT_4:
        MOVEQ     #2,D6
        ASL.L     #$8,D6
        MOVEA.L   (SP)+,A6
        BSR.S     FILEOPEN_CONT_6_CONT_CONT_2_CONT_CONT
        MOVEM.L   -$A(A5),D0-D1
        MOVEM.L   D0-D1,BufTgFNum
        LEA       FILE_WRITE_TAG_PROC(PC),A1
FILEOPEN_CONT_6_CONT_CONT_5:
        BSR.S     FILEOPEN_CONT_6_CONT_CONT_2_CONT_CONT_2
        DC.W      $A403                   ; A-line trap
        RTS
FILE_WRITE_TAG_PROC:
        BSR.S     FILEOPEN_CONT_6_CONT_CONT_2_CONT
        MOVE.W    D3,-2(A5)
        BRA.W     L_MFILEREAD_LOOP_NO_CONT_3
PreRdFileBlk:
        MOVEA.L   (SP)+,A6
        BSR.S     FILEOPEN_CONT_6_CONT_CONT_2_CONT_CONT
        MOVE.L    0(A1,D1.W),BufTgFNum
        MOVE.W    4(A1,D1.W),BufTgFFlg
        MOVE.L    D5,D0
        LSR.L     #$8,D0
        LSR.L     #$1,D0
        MOVE.W    D0,BufTgFBkNum
        BSR.W     L_MFILEREAD_LOOP_NO_CONT
        BSR.W     SRCHNODE_GT_CONT_CONT_2
        CMP.W     D3,D0
        BCS.S     FILEREAD_ISSUE
        LSR.L     #$8,D6
        LSR.L     #$1,D6
        ADD.W     D3,D6
        CMP.W     D6,D0
        BCC.S     FILEREAD_ISSUE
        CLR.W     -2(A5)
FILEREAD_ISSUE:
        LEA       L_MFILEREAD_LOOP_NO_CONT_2(PC),A1
        BRA.S     FILEOPEN_CONT_6_CONT_CONT_5
FileWrite:
        BSR.W     FSQUEUE_SETUP
        BSR.W     TstMod
        BNE.W     FILEWRITE_NO_3
        BSR.W     SEEK
        BNE.S     FILEWRITE_CONT
        TST.L     D2
        BMI.S     FILEWRITE_NO
        ADD.L     D2,D5
FILEWRITE_NO:
        MOVE.L    D5,D4
        ADD.L     D7,D4
        CMP.L     8(A1,D1.W),D4
        BLS.S     SAMELEN
        SUB.L     $C(A1,D1.W),D4
        BLS.S     FILEWRITE_NO_2
        BSR.W     LG2PHYS_NO_3
FILEWRITE_CONT:
        BNE.S     FILEWRITE_EXIT
FILEWRITE_NO_2:
        MOVE.L    D5,D4
        ADD.L     D7,D4
        MOVE.L    D4,8(A1,D1.W)
SAMELEN:
        MOVE.W    D5,D0
        ANDI.W    #$01FF,D0
        BEQ.S     WRMAIN
WRPART:
        BSR.W     HFSE_RDFILEBLK
        BNE.S     FILEWRITE_ERR
        MOVEQ     #1,D0
        BSR.S     DOPART
        BSET.B    #7,-2(A5)
WRMAIN:
        MOVE.L    D7,D4
        BEQ.S     FILEWRITE_DONE
        CMPI.L    #$200,D4
        BCS.S     WRPART
        ANDI.W    #$FE00,D4
        BSR.W     LG2PHYS_NO
        MOVEA.L   $20(A0),A5
        ADDA.L    $28(A0),A5
        BSR.W     PreRdFileBlk
        BNE.S     FILEWRITE_ERR
        BSR.S     FILEWRITE_CONT_2
        BRA.S     WRMAIN
FILEWRITE_DONE:
        MOVEQ     #0,D0
FILEWRITE_ERR:
        BSR.W     AdjEof
        MOVE.L    D5,$10(A1,D1.W)
FILEWRITE_EXIT:
        MOVE.L    $10(A1,D1.W),$2E(A0)
FILEWRITE_NO_3:
        BRA.W     FSQUEUE_DONE
FILEWRITE_CONT_2:
        SUB.L     D6,D7
        ADD.L     D6,$28(A0)
        ADD.L     D6,D5
        RTS
DOPART:
        MOVE.L    D5,D2
        ANDI.W    #$01FF,D2
        SUB.W     D2,D6
        CMP.L     D6,D7
        BCC.S     FILEWRITE_OK
        MOVE.L    D7,D6
FILEWRITE_OK:
        MOVEA.L   $20(A0),A3
        ADDA.L    $28(A0),A3
        BSR.S     FILEWRITE_CONT_2
        MOVEM.L   A0-A1,-(SP)
        MOVEA.L   A3,A0
        MOVEA.L   A5,A1
        ADDA.W    D2,A1
        TST.B     D0
        BGT.S     FILEWRITE_OK_2
        BMI.S     FILEWRITE_CONT_3
        EXG       A0,A1
FILEWRITE_OK_2:
        MOVE.L    D6,D0
        _BlockMove
FILEWRITE_ERR_2:
        MOVEQ     #0,D0
FILEWRITE_EXIT_2:
        MOVEM.L   (SP)+,A0-A1
        RTS
FILEWRITE_CONT_3:
        MOVEQ     #-36,D0
FILEWRITE_LOOP:
        CMPM.B    (A0)+,(A1)+
        BNE.S     FILEWRITE_EXIT_2
        SUBQ.W    #1,D6
        BNE.S     FILEWRITE_LOOP
        BRA.S     FILEWRITE_ERR_2
FlushFile:
        BSR.W     FSQUEUE_SETUP
        ST.B      ($0346).W
        BRA.S     FILECLOSE_CONT
FileClose:
        BSR.W     FSQUEUE_SETUP
        CLR.B     ($0346).W
FILECLOSE_CONT:
        BSR.W     RFNCall
        BEQ.S     FILECLOSE_CONT_2
        CMPI.W    #$FFCB,D0
        BNE.S     FILECLOSE_ERR
FILECLOSE_CONT_2:
        BSR.S     FILECLOSE_NO_3
FILECLOSE_ERR:
        BRA.W     FSQUEUE_DONE
FS_CUR_BUF_BLOCK:
        BSR.W     L_MFILEREAD_LOOP_NO_CONT
        MOVE.W    -2(A5),D3
        BCLR.B    #$0F,D3
        RTS
FILECLOSE_NO_3:
        MOVEA.L   (SP)+,A4
        BCLR.B    #7,4(A1,D1.W)
        BEQ.S     FILECLOSE_DISPOSE
        BSR.S     FS_CUR_BUF_BLOCK
        BPL.S     FILECLOSE_WRITE_DIR
        BSR.W     FILEOPEN_CONT_6_CONT_CONT_4
        BNE.S     FILECLOSE_FLUSH_EXIT
FILECLOSE_WRITE_DIR:
        MOVE.W    $1C(A1,D1.W),D3
        BSR.W     HFSE_READ_VBM_BLOCK
        BNE.S     FILECLOSE_FLUSH_EXIT
FILECLOSE_DIR_SCAN:
        MOVEQ     #0,D0
        MOVE.L    0(A1,D1.W),D3
FILECLOSE_CONT_5:
        CMP.L     $12(A5,D0.W),D3
        BEQ.S     FILECLOSE_OK_4
        BSR.W     CREATE_NEXT
        BCS.S     FILECLOSE_CONT_5
        MOVEQ     #-43,D0
        BRA.S     FILECLOSE_FLUSH_EXIT
FILECLOSE_OK_4:
        LEA       $16(A5,D0.W),A3
        BSR.S     FILECLOSE_CONT_6
        MOVE.L    Time,$2E(A5,D0.W)
        BSET.B    #7,-2(A5)
FILECLOSE_DISPOSE:
        TST.B     ($0346).W
        BNE.S     FILECLOSE_KEEP_FCB
        LEA       0(A1,D1.W),A3
        MOVEQ     #14,D0
FILECLOSE_CLR_FCB:
        CLR.W     (A3)+
        DBF       D0,FILECLOSE_CLR_FCB
FILECLOSE_KEEP_FCB:
        MOVEQ     #0,D0
FILECLOSE_FLUSH_EXIT:
        JMP       (A4)
FILECLOSE_CONT_6:
FP68K_CONT_128_LOOP_CONT_BODY:
        MOVE.L    A4,-(SP)
        LEA       4(A1,D1.W),A4
        MOVE.W    (A4)+,D3
        LSL.W     #7,D3
        BCC.S     FILECLOSE_CONT_7
        ADDA.W    #$000A,A3
FILECLOSE_CONT_7:
        MOVE.W    (A4)+,(A3)+
        MOVE.L    (A4)+,(A3)+
        MOVE.L    (A4)+,(A3)+
        MOVEA.L   (SP)+,A4
        RTS
GetEOF:
        BSR.W     FSQUEUE_SETUP
        BSR.S     RFNCall
        BNE.S     GETEOF_NO
        MOVE.L    8(A1,D1.W),$1C(A0)
GETEOF_NO:
        BRA.W     FSQUEUE_DONE
RFNCall:
        MOVEA.L   ($034E).W,A1
        CLR.L     D1
        MOVE.W    $18(A0),D1
        MOVE.L    D1,D2
        MOVEQ     #-51,D0
        DIVU.W    #$001E,D2
        SWAP      D2
        SUBQ.W    #2,D2
        BNE.S     RFNCALL_CONT
        CMP.W     (A1),D1
        BCC.S     RFNCALL_CONT
        MOVEQ     #-38,D0
        MOVE.L    0(A1,D1.W),D2
        BEQ.S     RFNCALL_CONT
        MOVEA.L   $14(A1,D1.W),A2
        BSR.W     FNDFILNAME_CONT_4
RFNCALL_CONT:
        TST.W     D0
        RTS
TstMod:
        BSR.S     RFNCall
        BNE.S     TSTMOD_EXIT
        MOVEQ     #-61,D0
        BTST.B    #0,4(A1,D1.W)
        BEQ.S     TSTMOD_EXIT
        BSR.W     SETVOLINFO_HFS_CONT_3
TSTMOD_EXIT:
        TST.W     D0
        RTS
Allocate:
        BSR.W     FSQUEUE_SETUP
        BSR.S     TstMod
        BNE.S     ALLOCATE_ERR
        MOVE.L    $24(A0),D4
        MOVEQ     #0,D0
        BSR.W     LG2PHYS_CONT_2
        BNE.S     ALLOCATE_ERR
        MOVE.L    D6,$28(A0)
        BSR.W     AdjEof
        MOVEQ     #-34,D0
        CMP.L     $24(A0),D6
        BCS.S     ALLOCATE_ERR
        MOVEQ     #0,D0
ALLOCATE_ERR:
        BRA.W     FSQUEUE_DONE
SetEOF:
        BSR.W     FSQUEUE_SETUP
        BSR.S     TstMod
        BNE.S     SETEOF_EXIT
        MOVE.L    $1C(A0),D7
        MOVE.L    D7,D4
        SUB.L     $C(A1,D1.W),D4
        BCS.S     ADJEOF_NO
        BHI.S     SETEOF_CONT_3
SETEOF_NO:
        MOVEQ     #0,D0
        MOVE.L    D7,8(A1,D1.W)
        CMP.L     $10(A1,D1.W),D7
        BCC.S     SETEOF_OK_2
        MOVE.L    D7,$10(A1,D1.W)
SETEOF_OK_2:
        BSR.S     AdjEof
SETEOF_EXIT:
        BRA.W     FSQUEUE_DONE
ADJEOF_NO:
        MOVEQ     #0,D6
        MOVE.W    6(A1,D1.W),D3
        MOVE.L    $1C(A2),D2
        MOVE.L    D7,D4
        BNE.S     ADJEOF_CONT_2
        CLR.W     6(A1,D1.W)
        BRA.S     ADJEOF_CONT_3
ADJEOF_CONT:
        MOVE.W    D5,D3
ADJEOF_CONT_2:
        ADD.L     D2,D6
        BSR.W     LG2PHYS_NEXT_2
        SUB.L     D2,D4
        BHI.S     ADJEOF_CONT
        CMP.L     $C(A1,D1.W),D6
        BCC.S     SETEOF_NO
        MOVE.W    D5,-(SP)
        MOVEQ     #1,D5
        BSR.W     LG2PHYS_CONT_9
        MOVE.W    (SP)+,D3
ADJEOF_CONT_3:
        BSR.W     LG2PHYS_CONT_10
        MOVE.L    D6,$C(A1,D1.W)
        BRA.S     SETEOF_NO
SETEOF_CONT_3:
        BSR.W     LG2PHYS_NO_3
        BNE.S     SETEOF_EXIT
        BRA.S     SETEOF_NO
AdjEof:
        MOVEM.L   D0-D6/A0-A2,-(SP)
        ADDA.W    D1,A1
        MOVE.L    (A1)+,D2
        BSET.B    #7,(A1)
        MOVE.W    (A1),D0
        MOVEM.L   (A1)+,D3-D6/A2
        MOVE.W    D0,D6
        BSR.W     HFSE_NEXT_CONT
        BNE.S     ADJEOF_FOUND_2
ADJEOF_FOUND:
        LEA       4(A1,D1.W),A0
        MOVE.W    (A0)+,D0
        EOR.W     D6,D0
        LSL.W     #7,D0
        BCS.S     ADJEOF_SKIP
        MOVE.W    D3,(A0)+
        MOVE.L    D4,(A0)+
        MOVE.L    D5,(A0)+
ADJEOF_SKIP:
        BSR.W     HFSE_ERR_9
        BEQ.S     ADJEOF_FOUND
ADJEOF_FOUND_2:
        MOVEM.L   (SP)+,D0-D6/A0-A2
        RTS
LG2PHYS_NO:
        MOVEM.L   D1-D2/D4-D5/D7,-(SP)
        MOVE.L    $1C(A2),D7
        MOVE.W    6(A1,D1.W),D3
        ADD.L     D5,D4
        SUBQ.L    #1,D4
        MOVEQ     #9,D1
        MOVEQ     #0,D6
        LSR.L     D1,D4
        LSR.L     D1,D7
        MOVE.L    D5,D2
        LSR.L     D1,D2
        BRA.S     LG2PHYS_CONT
LG2PHYS_NEXT:
        BSR.S     LG2PHYS_NEXT_2
        MOVE.W    D5,D3
        SUB.W     D7,D4
        SUB.W     D7,D2
LG2PHYS_CONT:
        CMP.W     D7,D2
        BCC.S     LG2PHYS_NEXT
        MOVE.W    D3,D0
        SUBQ.W    #2,D0
        MULU.W    D7,D0
        ADD.W     D2,D0
        ADD.W     $24(A2),D0
        MOVE.W    D0,-(SP)
LG2PHYS_OK:
        MOVE.W    D7,D0
        SUB.W     D2,D0
        ADD.W     D0,D6
        SUB.W     D0,D4
        BMI.S     LG2PHYS_DONE
        BSR.S     LG2PHYS_NEXT_2
        MOVEQ     #0,D2
        ADDQ.W    #1,D3
        CMP.W     D3,D5
        BEQ.S     LG2PHYS_OK
LG2PHYS_DONE:
        MOVE.W    (SP)+,D3
        MOVE.W    D3,D0
        ADD.W     D6,D0
        MOVE.W    $24(A2),D4
        MULU.W    $1A(A2),D7
        ADD.W     D4,D7
        CMP.W     D7,D0
        BHI.S     LG2PHYS_ERR
        CMP.W     D4,D3
        BCS.S     LG2PHYS_ERR
        ASL.L     D1,D6
        MOVEM.L   (SP)+,D1-D2/D4-D5/D7
        CMP.L     D4,D6
        BLS.S     LG2PHYS_NO_2
        MOVE.L    D4,D6
LG2PHYS_NO_2:
        RTS
LG2PHYS_ERR:
        MOVEQ     #27,D0
        _SysError
LG2PHYS_NEXT_2:
        MOVEM.L   D0/A2,-(SP)
        MOVEA.L   $50(A2),A2
        MOVE.W    D3,D0
        SUBQ.W    #2,D0
        MULU.W    #$000C,D0
        ROR.L     #$4,D0
        ASL.W     #1,D0
        MOVE.L    0(A2,D0.W),D5
        CLR.W     D0
        ROL.L     #$4,D0
        ADDI.W    #$000C,D0
        ROL.L     D0,D5
        ANDI.W    #$0FFF,D5
        MOVEM.L   (SP)+,D0/A2
        RTS
LG2PHYS_NO_3:
        MOVE.L    D4,D0
LG2PHYS_CONT_2:
        MOVEM.L   D1-D5/D7/A0-A3,-(SP)
        MOVE.L    $1C(A2),D7
        MOVE.L    D7,D6
        MULU.W    $2A(A2),D6
        CMP.L     D6,D4
        BLS.S     LG2PHYS_NO_4
        MOVE.L    D6,D4
LG2PHYS_NO_4:
        CMP.L     D0,D4
        BCC.S     LG2PHYS_OK_2
        MOVEQ     #-34,D0
LG2PHYS_EXIT:
        MOVEM.L   (SP)+,D1-D5/D7/A0-A3
        RTS
LG2PHYS_OK_2:
        MOVE.L    $C(A1,D1.W),D2
        MOVEQ     #0,D6
        MOVE.W    6(A1,D1.W),D3
        BNE.S     LG2PHYS_CONT_3
        BSR.S     LG2PHYS_NEXT_3
        MOVE.W    D5,6(A1,D1.W)
        MOVE.W    D5,D3
        MOVEQ     #1,D5
        BSR.W     LG2PHYS_CONT_9
        BRA.S     LG2PHYS_CONT_5
LG2PHYS_ERR_2:
        MOVE.W    D5,D3
LG2PHYS_CONT_3:
        BSR.S     LG2PHYS_NEXT_2
        CMPI.W    #1,D5
        BNE.S     LG2PHYS_ERR_2
LG2PHYS_NO_5:
        CMP.W     $1A(A2),D3
        BHI.S     LG2PHYS_OK_3
        ADDQ.W    #1,D3
        BSR.S     LG2PHYS_NEXT_2
        SUBQ.W    #1,D3
        TST.W     D5
        BNE.S     LG2PHYS_OK_3
        MOVE.W    D3,D5
        ADDQ.W    #1,D5
LG2PHYS_CONT_4:
        BSR.W     LG2PHYS_CONT_9
        MOVE.W    D5,D3
        MOVEQ     #1,D5
        BSR.S     LG2PHYS_CONT_9
LG2PHYS_CONT_5:
        ADD.L     D7,D6
        ADD.L     D7,D2
        SUBQ.W    #1,$2A(A2)
        CMP.L     D6,D4
        BHI.S     LG2PHYS_NO_5
        MOVE.L    D2,$C(A1,D1.W)
        ST.B      6(A2)
        MOVEQ     #0,D0
        BRA.S     LG2PHYS_EXIT
LG2PHYS_OK_3:
        BSR.S     LG2PHYS_NEXT_3
        BRA.S     LG2PHYS_CONT_4
LG2PHYS_NEXT_3:
        MOVEM.L   D0-D4/D6/A1/A3,-(SP)
        SUB.L     D6,D4
        CMP.L     $20(A2),D4
        BCC.S     LG2PHYS_OK_4
        MOVE.L    $20(A2),D4
LG2PHYS_OK_4:
        MOVEA.L   $50(A2),A1
        MOVEA.W   $1A(A2),A3
        ADDQ.W    #1,A3
        MOVEQ     #0,D5
        MOVEQ     #2,D0
        MOVEQ     #2,D2
        MOVEQ     #0,D3
        MOVEQ     #0,D6
        CLR.W     -(SP)
LG2PHYS_NO_6:
        MOVE.B    (A1)+,D1
        LSL.W     #8,D1
        BCHG.B    #0,D5
        BNE.S     LG2PHYS_ERR_3
        MOVE.B    (A1),D1
        LSR.W     #4,D1
        BRA.S     LG2PHYS_CONT_6
LG2PHYS_ERR_3:
        MOVE.B    (A1)+,D1
        ANDI.W    #$0FFF,D1
LG2PHYS_CONT_6:
        BNE.S     LG2PHYS_NO_8
        ADD.L     D7,D3
        CMP.L     D6,D3
        BLS.S     LG2PHYS_NO_7
        MOVE.L    D3,D6
        MOVE.W    D2,(SP)
        CMP.L     D4,D3
        BCC.S     LG2PHYS_CONT_8
LG2PHYS_NO_7:
        ADDQ.W    #1,D0
        BRA.S     LG2PHYS_CONT_7
LG2PHYS_NO_8:
        ADDQ.W    #1,D0
        MOVE.W    D0,D2
        MOVEQ     #0,D3
LG2PHYS_CONT_7:
        CMP.W     A3,D0
        BLS.S     LG2PHYS_NO_6
LG2PHYS_CONT_8:
        MOVE.W    (SP)+,D5
        MOVEM.L   (SP)+,D0-D4/D6/A1/A3
        RTS
LG2PHYS_CONT_9:
        MOVEM.L   D0/D6/A2,-(SP)
        MOVEA.L   $50(A2),A2
        MOVE.W    D3,D0
        SUBQ.W    #2,D0
        MULU.W    #$000C,D0
        ROR.L     #$4,D0
        ASL.W     #1,D0
        MOVE.L    0(A2,D0.W),D6
        SWAP      D0
        LSR.W     #8,D0
        LSR.W     #4,D0
        ADDI.W    #$000C,D0
        ROL.L     D0,D6
        ANDI.W    #$F000,D6
        OR.W      D5,D6
        ROR.L     D0,D6
        SWAP      D0
        MOVE.L    D6,0(A2,D0.W)
        MOVEM.L   (SP)+,D0/D6/A2
        RTS
LG2PHYS_CONT_10:
        TST.W     D3
        BEQ.S     LG2PHYS_CONT_11
LG2PHYS_NO_9:
        BSR.W     LG2PHYS_NEXT_2
        MOVE.W    D5,-(SP)
        CLR.W     D5
        BSR.S     LG2PHYS_CONT_9
        ADDQ.W    #1,$2A(A2)
        MOVE.W    (SP)+,D3
        CMPI.W    #1,D3
        BNE.S     LG2PHYS_NO_9
        ST.B      6(A2)
LG2PHYS_CONT_11:
        RTS
