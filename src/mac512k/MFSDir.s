; MFSDir.s
; MFS catalog: create, delete, rename, file info
; $003F04-$00448C

OpenRF:
        BSR.W     FSQUEUE_SETUP
        CLR.B     ($0347).W
        BRA.S     FILEOPEN_CONT
FileOpen:
        BSR.W     FSQUEUE_SETUP
        ST.B      ($0347).W
FILEOPEN_CONT:
        BSR.S     SETVOLINFO_HFS_CONT_3_CONT
FILEOPEN_CONT_2:
        TST.L     0(A1,D1.W)
        BEQ.S     FILEOPEN_CONT_2_CONT_3
        BSR.S     HFSE_NEXT
        BCS.S     FILEOPEN_CONT_2
        MOVEQ     #-42,D0
FILEOPEN_CONT_2_CONT:
        CLR.W     $18(A0)
FILEOPEN_CONT_2_CONT_2:
        BRA.W     FSQUEUE_DONE
FILEOPEN_CONT_2_CONT_3:
        MOVE.W    D1,$18(A0)
        ADD.L     A1,D1
        BSR.W     FndFilName
        BNE.S     FILEOPEN_CONT_2_CONT
        MOVEA.L   D1,A3
        MOVE.W    -2(A1),D7
        BCLR.B    #$0F,D7
        MOVE.W    (A5),D3
        ANDI.W    #$01FF,D3
        MOVE.L    $1C(A0),D0
        MOVEA.L   D0,A4
        BEQ.S     FILEOPEN_CONT_2_CONT_4
        ADDQ.L    #8,A4
        CLR.W     (A4)+
FILEOPEN_CONT_2_CONT_4:
        LEA       $12(A5),A5
        MOVE.L    (A5)+,D2
        MOVE.W    (A5)+,D4
        MOVE.L    (A5)+,D5
        MOVE.L    (A5)+,D6
        TST.B     ($0347).W
        BNE.S     FILEOPEN_CONT_2_CONT_5
        BSET.B    #9,D3
        MOVE.W    (A5)+,D4
        MOVE.L    (A5)+,D5
        MOVE.L    (A5)+,D6
FILEOPEN_CONT_2_CONT_5:
        CMPI.B    #1,$1B(A0)
        BNE.S     FILEOPEN_CONT_2_NO
        BCLR.B    #8,D3
        BRA.S     FILEOPEN_CONT_2_CONT_8
FILEOPEN_CONT_2_NO:
        MOVEQ     #-54,D0
        BCHG.B    #8,D3
        BNE.S     FILEOPEN_CONT_2_CONT
        BSR.W     HFSE_NEXT_CONT
        BNE.S     FILEOPEN_CONT_2_CONT_8
FILEOPEN_CONT_2_CONT_6:
        MOVE.W    4(A1,D1.W),D0
        EOR.W     D3,D0
        ANDI.W    #$0300,D0
        BNE.S     FILEOPEN_CONT_2_CONT_7
        MOVE.W    D1,$18(A0)
        MOVEQ     #-49,D0
        BRA.S     FILEOPEN_CONT_2_CONT_2
FILEOPEN_CONT_2_CONT_7:
        BSR.W     HFSE_ERR_9
        BEQ.S     FILEOPEN_CONT_2_CONT_6
FILEOPEN_CONT_2_CONT_8:
        MOVE.L    D2,(A3)+
        MOVE.W    D3,(A3)+
        MOVE.W    D4,(A3)+
        MOVE.L    D5,(A3)+
        MOVE.L    D6,(A3)+
        CLR.L     (A3)+
        MOVE.L    A2,(A3)+
        MOVE.L    A4,(A3)+
        MOVE.W    D7,(A3)
        MOVEQ     #0,D0
        BRA.S     CREATE_ERR_2
Create:
        BSR.W     FSQUEUE_SETUP
        BSR.W     FndFilName
        BNE.S     CREATE_ERR
        MOVEQ     #-48,D0
CREATE_ERR:
        CMPI.W    #$FFD5,D0
        BEQ.S     CREATE_NO_7
CREATE_ERR_2:
        BRA.W     FSQUEUE_DONE
CREATE_NO_7:
        MOVEQ     #-37,D0
        TST.W     D2
        BEQ.S     CREATE_ERR_2
        BSR.W     SETVOLINFO_HFS_CONT_3
        BNE.S     CREATE_ERR_2
        BSR.S     CREATE_CONT_8
        BNE.S     CREATE_ERR_2
        MOVE.W    D5,D0
        MOVEA.L   A5,A1
CREATE_CONT_6:
        CLR.W     (A1)+
        SUBQ.W    #2,D0
        BHI.S     CREATE_CONT_6
        BSET.B    #7,(A5)
        MOVE.B    $1A(A0),1(A5)
        MOVE.L    $26(A2),$12(A5)
        ADDQ.L    #1,$26(A2)
        LEA       $2A(A5),A5
        MOVE.L    Time,(A5)
        MOVE.L    (A5)+,(A5)+
        MOVE.B    D2,(A5)+
        BEQ.S     CREATE_EMPTY
CREATE_LOOP:
        MOVE.B    (A4)+,(A5)+
        SUBQ.B    #1,D2
        BHI.S     CREATE_LOOP
CREATE_EMPTY:
        ST.B      6(A2)
        ADDQ.W    #1,$14(A2)
        MOVEQ     #0,D0
        BRA.S     CREATE_ERR_2
CREATE_CONT_8:
        MOVEA.L   (SP)+,A3
        MOVEQ     #52,D5
        ADD.W     D2,D5
        BCLR.B    #0,D5
        BSR.W     FILEFILETFSETCATINFO_HFS_CONT_2_CONT
        BRA.S     CREATE_CONT_9
CREATE_NO_8:
        BSR.W     FILEWRITE_NEXT
CREATE_CONT_9:
        BNE.S     CREATE_ERR_5
        MOVEQ     #0,D0
CREATE_CONT_10:
        TST.B     0(A5,D0.W)
        BEQ.S     CREATE_FOUND
        BSR.S     CREATE_NEXT
        BCS.S     CREATE_CONT_10
CREATE_FOUND:
        MOVE.W    D0,D4
        ADD.W     D5,D4
        CMPI.W    #$0200,D4
        BCC.S     CREATE_NO_8
        BSET.B    #7,-2(A5)
        LEA       0(A5,D0.W),A5
        CLR.L     $5A(A2)
        MOVEQ     #0,D0
CREATE_ERR_5:
        JMP       (A3)
CREATE_NEXT:
        MOVEQ     #0,D6
        MOVE.B    $32(A5,D0.W),D6
        ADD.W     D6,D0
        ADDI.W    #$0034,D0
        BCLR.B    #0,D0
        CMPI.W    #$01CC,D0
        RTS
CREATE_OK_5:
        MOVE.L    A1,-(SP)
        MOVE.L    $12(A5),D2
        BSR.W     HFSE_NEXT_CONT
        BEQ.S     CREATE_FOUND_3
        MOVEQ     #0,D0
CREATE_CONT_17:
        MOVEA.L   (SP)+,A1
        RTS
CREATE_FOUND_3:
        MOVE.W    D1,$18(A0)
        MOVEQ     #-47,D0
        BRA.S     CREATE_CONT_17
Delete:
        BSR.W     FSQUEUE_SETUP
        BSR.W     FILEFILETFSETCATINFO_HFS_CONT_2
        MOVEQ     #-45,D0
        BTST.B    #0,(A5)
        BNE.S     HFSCATMOVE_OK_5
        BSR.S     CREATE_OK_5
        BNE.S     HFSCATMOVE_OK_5
        SUBQ.W    #1,$14(A2)
        ST.B      6(A2)
        MOVE.W    $16(A5),D3
        BSR.W     LG2PHYS_CONT_10
        MOVE.W    $20(A5),D3
        BSR.W     LG2PHYS_CONT_10
        BSR.S     HFSCATMOVE_CONT_3
        MOVEQ     #0,D0
HFSCATMOVE_OK_5:
        BRA.W     FSQUEUE_DONE
HFSCATMOVE_CONT_2:
        MOVEQ     #0,D0
        MOVE.B    $32(A5),D0
        ADDI.W    #$0034,D0
        BCLR.B    #0,D0
        RTS
HFSCATMOVE_CONT_3:
        MOVEM.L   D0/A0-A1/A5,-(SP)
        BSET.B    #7,-2(A1)
        CLR.L     $5A(A2)
        MOVEA.L   A5,A0
        BSR.S     HFSCATMOVE_CONT_2
        ADDA.L    D0,A5
        ADDA.W    #$0200,A1
HFSCATMOVE_CONT_4:
        CMPA.L    A1,A5
        BCC.S     HFSCATMOVE_DONE
        MOVE.W    (A5)+,(A0)+
        BRA.S     HFSCATMOVE_CONT_4
HFSCATMOVE_DONE:
        CLR.W     (A0)+
        CMPA.L    A1,A0
        BCS.S     HFSCATMOVE_DONE
        MOVEM.L   (SP)+,D0/A0-A1/A5
        RTS
RENAME_FINDSLOT:
        BSR.S     RENAME_FINDSLOT_SEARCH
RENAME_FINDSLOT_RETRY:
        MOVE.W    ($03A2).W,D0
        MOVEA.L   ($03DE).W,A5
        MOVEA.L   A5,A3
        BGT.S     RENAME_FINDSLOT_RETRY
        RTS
RENAME_FINDSLOT_SEARCH:
        MOVE.W    #1,($03A2).W
        BSR.W     CREATE_CONT_8
        MOVE.W    D0,($03A2).W
        MOVE.L    A5,($03DE).W
        RTS
Rename:
        BSR.W     FSQUEUE_SETUP
        MOVE.L    $1C(A0),D2
        BSR.W     DTRMV1_CONT_7
        BNE.W     RENAME_ERR_5
        TST.W     D2
        BEQ.W     RENAME_NO_3
        MOVEA.L   A2,A1
        MOVE.W    D3,D7
        MOVEM.L   D2/A4,($03D6).W
        BSR.W     DTRMV1_NO_4
        BNE.S     RENAME_EXIT
        CMPA.L    A1,A2
        BEQ.S     RENAME_SAMEVOL
        TST.W     D7
        BEQ.S     RENAME_SAMEVOL
RENAME_BADNAME:
        MOVEQ     #-37,D0
RENAME_EXIT:
        BRA.W     FSQUEUE_DONE
RENAME_SAMEVOL:
        BSR.W     SETVOLINFO_HFS_CONT_3
        BNE.S     RENAME_EXIT
        MOVE.L    A0,-(SP)
        MOVE.W    D2,D0
        MOVEA.L   A4,A0
        MOVEM.L   ($03D6).W,D2/A4
        SWAP      D0
        MOVE.W    D2,D0
        MOVEA.L   A4,A1
        _CmpString
        MOVEA.L   (SP)+,A0
        BEQ.S     RENAME_MOVE
        BSR.W     FNDFILNAME_OK
        BNE.S     RENAME_CHKERR
        MOVEQ     #-48,D0
RENAME_CHKERR:
        CMPI.W    #$FFD5,D0
        BNE.S     RENAME_EXIT
RENAME_MOVE:
        BSR.W     FndFilName
        BNE.S     RENAME_EXIT
        MOVEA.L   SP,A4
        MOVEA.L   A5,A3
        BSR.W     HFSCATMOVE_CONT_2
RENAME_PUSH_LOOP:
        MOVE.W    -2(A3,D0.W),-(SP)
        SUBQ.W    #2,D0
        BGT.S     RENAME_PUSH_LOOP
        BSR.W     HFSCATMOVE_CONT_3
        MOVE.L    ($03D6).W,D2
        BSR.W     RENAME_FINDSLOT
        BNE.S     HFSCATMOVE_ERR_5
        MOVEQ     #24,D0
HFSCATMOVE_LOOP_2:
        MOVE.W    (SP)+,(A5)+
        DBF       D0,HFSCATMOVE_LOOP_2
        MOVEA.L   A4,SP
        MOVEM.L   ($03D6).W,D2/A4
        MOVE.B    D2,(A5)+
HFSCATMOVE_OK_6:
        MOVE.B    (A4)+,(A5)+
        SUBQ.W    #1,D2
        BGT.S     HFSCATMOVE_OK_6
        BSR.S     HFSCATMOVE_CONT_6
HFSCATMOVE_OK_6_CONT:
        MOVEQ     #0,D0
HFSCATMOVE_ERR_4:
        BRA.S     RENAME_EXIT
HFSCATMOVE_ERR_5:
        MOVE.B    $32(SP),D2
        BSR.W     RENAME_FINDSLOT
        BEQ.S     HFSCATMOVE_NO_5
        MOVEA.L   A4,SP
        MOVEQ     #-59,D0
        BRA.S     HFSCATMOVE_ERR_4
HFSCATMOVE_NO_5:
        MOVE.W    (SP)+,(A5)+
        CMPA.L    SP,A4
        BNE.S     HFSCATMOVE_NO_5
        BSR.S     HFSCATMOVE_CONT_6
        MOVEQ     #-33,D0
        BRA.S     HFSCATMOVE_ERR_4
HFSCATMOVE_CONT_6:
        MOVE.L    $12(A3),D2
        BSR.W     SRCHNODE_GT_CONT_CONT
        BSR.W     HFSE_NEXT_CONT
        BNE.S     HFSCATMOVE_ERR_6
HFSCATMOVE_OK_7:
        MOVE.W    D0,$1C(A1,D1.W)
        BSR.W     HFSE_ERR_9
        BEQ.S     HFSCATMOVE_OK_7
HFSCATMOVE_ERR_6:
        RTS
RENAME_ERR_5:
        CMPI.W    #$FFDD,D0
        BNE.S     HFSCATMOVE_ERR_4
        TST.W     D2
        BNE.W     RENAME_BADNAME
RENAME_NO_3:
        TST.W     D3
        BEQ.S     HFSCATMOVE_ERR_4
        BSR.W     DTRMV1_NO_4
        BNE.S     HFSCATMOVE_ERR_4
        BSR.W     SETVOLINFO_HFS_CONT_3
        BNE.S     HFSCATMOVE_ERR_4
        TST.W     $48(A2)
        BEQ.S     HFSCATMOVE_ERR_4
        ST.B      6(A2)
        LEA       $2C(A2),A2
        MOVEA.L   $1C(A0),A1
        MOVE.B    (A1)+,D0
        SUBQ.B    #1,D0
        CMPI.B    #$1B,D0
        BLS.S     HFSCATMOVE_NO_5_ERR_CONT
        MOVEQ     #27,D0
HFSCATMOVE_NO_5_ERR_CONT:
        MOVE.B    D0,(A2)+
HFSCATMOVE_NO_5_ERR_CONT_2:
        MOVE.B    (A1)+,(A2)+
        SUBQ.B    #1,D0
        BHI.S     HFSCATMOVE_NO_5_ERR_CONT_2
        BRA.S     HFSCATMOVE_OK_6_CONT
SetFilType:
        BSR.W     FSQUEUE_SETUP
        MOVE.B    $1A(A0),D1
        MOVE.B    $1C(A0),$1A(A0)
        BSR.W     FndFilName
        BNE.S     SETFILTYPE_NO
        MOVEQ     #-48,D0
SETFILTYPE_NO:
        MOVE.B    D1,$1A(A0)
        CMPI.W    #$FFD5,D0
        BNE.S     RSTFILLOCK_ERR
        BSR.S     FILEFILETFSETCATINFO_HFS_CONT_2
        MOVE.B    $1C(A0),1(A5)
        BRA.W     RSTFILLOCK_CONT_3
SetFilLock:
        BSR.W     FSQUEUE_SETUP
        ST.B      ($0348).W
        BRA.S     RSTFILLOCK_CONT
RstFilLock:
        BSR.W     FSQUEUE_SETUP
        CLR.B     ($0348).W
RSTFILLOCK_CONT:
        BSR.S     FILEFILETFSETCATINFO_HFS_CONT_2
        TST.B     ($0348).W
        BEQ.S     RSTFILLOCK_CONT_2
        BSET.B    #0,(A5)
        BNE.S     RSTFILLOCK_OK
        BRA.S     RSTFILLOCK_CONT_3
RSTFILLOCK_CONT_2:
        BCLR.B    #0,(A5)
        BEQ.S     RSTFILLOCK_OK
RSTFILLOCK_CONT_3:
        BSET.B    #7,-2(A1)
RSTFILLOCK_OK:
        MOVEQ     #0,D0
RSTFILLOCK_ERR:
        BRA.W     FSQUEUE_DONE
SetFileInfo:
        BSR.W     FSQUEUE_SETUP
        BSR.S     FILEFILETFSETCATINFO_HFS_CONT_2
        MOVEM.L   $20(A0),D1-D4
        MOVEM.L   D1-D4,2(A5)
        BRA.S     RSTFILLOCK_CONT_3
FILEFILETFSETCATINFO_HFS_CONT_2:
        MOVE.L    (SP)+,($03DE).W
        BSR.S     FndFilName
        BNE.S     RSTFILLOCK_ERR
        BSR.W     SETVOLINFO_HFS_CONT_3
        BNE.S     RSTFILLOCK_ERR
        MOVEA.L   ($03DE).W,A3
        JMP       (A3)
FILEFILETFSETCATINFO_HFS_CONT_2_CONT:
        MOVE.W    $18(A2),D4
        MOVE.W    $16(A2),D3
        ADD.W     D3,D4
        BSR.S     SRCHNODE_GT_CONT_CONT
        CMP.W     D3,D0
        BCS.S     FILEFILETFSETCATINFO_HFS_CONT_2_CONT_2
        CMP.W     D4,D0
        BCS.S     FILEFILETFSETCATINFO_HFS_CONT_2_CONT_3
FILEFILETFSETCATINFO_HFS_CONT_2_CONT_2:
        MOVEQ     #0,D0
FILEFILETFSETCATINFO_HFS_CONT_2_CONT_3:
        MOVE.W    D3,($0342).W
        MOVE.W    D4,($0344).W
        MOVE.W    D0,($0340).W
        BEQ.S     FILEWRITE_NEXT
        MOVEQ     #0,D0
        RTS
FILEWRITE_NEXT:
        MOVE.W    ($0342).W,D3
        ADDQ.W    #1,($0342).W
        CMP.W     ($0344).W,D3
        BCC.S     SRCHNODE_GT_CONT
        CMP.W     ($0340).W,D3
        BEQ.S     FILEWRITE_NEXT
        BRA.W     HFSE_READ_VBM_BLOCK
SRCHNODE_GT_CONT:
        MOVEQ     #-33,D0
        RTS
SRCHNODE_GT_CONT_CONT:
        MOVEA.L   $54(A2),A5
SRCHNODE_GT_CONT_CONT_2:
        MOVE.W    -2(A5),D0
        ANDI.W    #$7FFF,D0
        RTS
FndFilName:
        BSR.W     DTRMV1_NO_4
        BEQ.S     FNDFILNAME_OK
FNDFILNAME_CONT:
        RTS
FNDFILNAME_OK:
        BSR.S     FNDFILNAME_CONT_4
        BNE.S     FNDFILNAME_CONT
        MOVEA.L   (SP)+,A3
        MOVE.W    $14(A2),D7
        BEQ.S     GETFILEINFO_OK_8
        BSR.S     FILEFILETFSETCATINFO_HFS_CONT_2_CONT
GETFILEINFO_CONT_8:
        BEQ.S     GETFILEINFO_OK_9
        CMPI.W    #$FFDF,D0
        BNE.S     GETFILEINFO_ERR_7
GETFILEINFO_OK_8:
        MOVEQ     #-43,D0
        BRA.S     GETFILEINFO_ERR_7
GETFILEINFO_OK_9:
        MOVEQ     #0,D0
        MOVEA.L   A4,A1
GETFILEINFO_CONT_9:
        MOVE.W    D0,D4
        TST.B     0(A5,D4.W)
        BEQ.S     GETFILEINFO_NO_9
        MOVE.B    1(A5,D4.W),D6
        CMP.B     $1A(A0),D6
        BNE.S     GETFILEINFO_SKIP_3
        MOVE.L    A0,-(SP)
        LEA       $32(A5,D4.W),A0
        MOVEQ     #0,D0
        MOVE.B    (A0)+,D0
        SWAP      D0
        MOVE.W    D2,D0
        _CmpString
        MOVEA.L   (SP)+,A0
        BEQ.S     GETFILEINFO_FOUND_3
GETFILEINFO_SKIP_3:
        SUBQ.W    #1,D7
        BEQ.S     GETFILEINFO_OK_8
        MOVE.W    D4,D0
        BSR.W     CREATE_NEXT
        BCS.S     GETFILEINFO_CONT_9
GETFILEINFO_NO_9:
        BSR.W     FILEWRITE_NEXT
        BRA.S     GETFILEINFO_CONT_8
GETFILEINFO_FOUND_3:
        MOVEA.L   A5,A1
        LEA       0(A5,D4.W),A5
GETFILEINFO_ERR_7:
        JMP       (A3)
FNDFILNAME_CONT_4:
        BSR.W     HFSE_NO_9_CONT_3
        BNE.S     FNDFILNAME_ERR_3
        TST.W     $48(A2)
        BNE.S     FNDFILNAME_ERR_3
        MOVEQ     #-53,D0
FNDFILNAME_ERR_3:
        TST.W     D0
        RTS
GetFileInfo:
        BSR.W     FSQUEUE_SETUP
        MOVE.W    $1C(A0),D1
        BNE.S     GETFILEINFO_CONT_2
        BSR.W     FndFilName
        BNE.S     GETFILEINFO_ERR_2
        BRA.S     GETFILEINFO_CONT_11_CONT_NO
GETFILEINFO_CONT_2:
        BSR.W     DTRMV1
        BNE.S     GETFILEINFO_ERR_2
        BSR.S     FNDFILNAME_CONT_4
        BNE.S     GETFILEINFO_ERR_2
        CMP.W     $14(A2),D1
        BHI.S     GETFILEINFO_ERR_8
        MOVE.W    $18(A2),D5
        MOVE.W    $16(A2),D3
        ADD.W     D3,D5
        MOVE.W    $5A(A2),D7
        BEQ.S     GETFILEINFO_OK_11
        CMP.W     D7,D1
        BCS.S     GETFILEINFO_OK_11
        MOVE.W    $5C(A2),D3
        BRA.S     GETFILEINFO_CONT_10
GETFILEINFO_OK_11:
        MOVEQ     #1,D7
GETFILEINFO_CONT_10:
        CMP.W     D5,D3
        BCC.S     GETFILEINFO_ERR_8
        MOVE.W    D3,$5C(A2)
        MOVE.W    D7,$5A(A2)
        BSR.W     HFSE_READ_VBM_BLOCK
        BNE.S     GETFILEINFO_ERR_8
        MOVEQ     #0,D0
GETFILEINFO_CONT_11:
        MOVEQ     #0,D6
        TST.B     0(A5,D0.W)
        BEQ.S     GETFILEINFO_OK_12
        CMP.W     D7,D1
        BEQ.S     GETFILEINFO_OK_13
        ADDQ.W    #1,D7
        BSR.W     CREATE_NEXT
        BCS.S     GETFILEINFO_CONT_11
GETFILEINFO_OK_12:
        ADDQ.W    #1,D3
        BRA.S     GETFILEINFO_CONT_10
GETFILEINFO_ERR_8:
        MOVEQ     #-43,D0
GETFILEINFO_ERR_2:
        BRA.W     FSQUEUE_DONE
GETFILEINFO_OK_13:
        LEA       0(A5,D0.W),A5
        LEA       $32(A5),A3
        MOVE.L    $12(A0),D0
        BEQ.S     GETFILEINFO_CONT_11_CONT_NO
        MOVEA.L   D0,A4
        MOVE.B    (A3),D0
GETFILEINFO_CONT_12:
        MOVE.B    (A3)+,(A4)+
        SUBQ.B    #1,D0
        BCC.S     GETFILEINFO_CONT_12
GETFILEINFO_CONT_11_CONT_NO:
        LEA       $1E(A0),A4
        MOVEQ     #24,D0
        LEA       (A5),A3
GETFILEINFO_LOOP_6:
        MOVE.W    (A3)+,(A4)+
        DBF       D0,GETFILEINFO_LOOP_6
        BSR.W     CREATE_OK_5
        BNE.S     GETFILEINFO_ERR_3
        BCLR.B    #7,$1E(A0)
GETFILEINFO_FOUND_2:
        MOVEQ     #0,D0
        BRA.S     GETFILEINFO_ERR_2
GETFILEINFO_ERR_3:
        LEA       $34(A0),A3
        MOVEA.L   ($034E).W,A1
        BSR.W     FILECLOSE_CONT_6
        BSR.W     HFSE_ERR_9
        BEQ.S     GETFILEINFO_ERR_3
        BRA.S     GETFILEINFO_FOUND_2
SEEK:
        CLR.L     $28(A0)
        MOVEQ     #-50,D0
        MOVE.L    $24(A0),D7
        BMI.S     SEEK_EXIT
        MOVE.L    $2E(A0),D2
        MOVE.L    $10(A1,D1.W),D5
        MOVE.L    8(A1,D1.W),D4
        MOVE.B    $2D(A0),D0
        ROXR.B    #2,D0
        BCC.S     SEEK_MODE_AT_OR_START
        BMI.S     SEEK_ADD_OFFSET
        MOVE.L    D4,D5
SEEK_ADD_OFFSET:
        ADD.L     D2,D5
        BRA.S     SEEK_CHECK
SEEK_MODE_AT_OR_START:
        BPL.S     SEEK_CHECK
        MOVE.L    D2,D5
SEEK_CHECK:
        BPL.S     SEEK_CHECK_EOF
        MOVEQ     #-40,D0
        BRA.S     SEEK_EXIT
SEEK_CHECK_EOF:
        MOVE.L    D5,D2
        SUB.L     D4,D2
        BLE.S     SEEK_OK
        MOVE.L    D4,D5
SEEK_OK:
        MOVE.L    D5,$10(A1,D1.W)
        MOVEQ     #0,D0
SEEK_EXIT:
        RTS
