; RMGR.s
; Resource Manager
; $00D724-$00E436

RESOURCE_MAP:
        DC.W      $0000,$0100,$0000,$0100,$0000,$0000,$0000,$001E
        DC.W      $0000,$0000,$0000,$0000,$001C,$001E,$FFFF,$0000
InitResources:
        BSR.W     RESMGR_PROLOG
        LEA       TheZone,A3
        MOVE.L    (A3),-(SP)
        MOVE.L    SysZone,(A3)
        LEA       ($0AD8).W,A1
        BSR.S     NewMap
        MOVE.L    (SP)+,(A3)
        MOVE.W    D6,8(A6)
        TST.L     D0
        BLE.S     INITRESOURCES_EXIT
        LEA       ($0A50).W,A0
        MOVE.L    A2,(A0)+
        MOVE.L    A2,(A0)+
        MOVE.W    D6,(A0)+
        MOVE.W    D6,(A0)
        BSR.S     INITRES_LOADALL
INITRESOURCES_EXIT:
        BRA.W     CMP_WRITE_MAP_CONT_15
INITRES_LOADALL:
        ST.B      ($0A5E).W
        BSR.W     RETURNS_21
        BSR.W     STDMAPENTRY_CONT_2
        BMI.S     INITRES_LOADALL_DONE
INITRES_LOADALL_LOOP:
        CLR.L     8(A2)
        BTST.B    #2,4(A2)
        BEQ.S     INITRES_LOADALL_NEXT
        BSR.W     RETURNS_28_CONT
INITRES_LOADALL_NEXT:
        BSR.W     STDMAPENTRY_CONT_3
        BEQ.S     INITRES_LOADALL_LOOP
INITRES_LOADALL_DONE:
        RTS
NewMap:
        MOVEQ     #16,D0
        _NewHandle
        BMI.S     NEWMAP_ERR_3
        MOVEA.L   A0,A2
        BSR.W     CHECKLOAD_CONT_9
        BSR.W     OPENRES_FORK
        BEQ.S     NEWMAP_GETEOF
        CMPI.W    #$FFCF,D0
        BNE.S     NEWMAP_ERR_2
        CLR.W     ($0A60).W
        MOVEA.L   A2,A0
        _DisposHandle
        RTS
NEWMAP_GETEOF:
        _GetEOF
        MOVE.W    #$FFD9,($0A60).W
        TST.L     $1C(A0)
        BEQ.S     NEWMAP_ERR
        MOVEQ     #16,D0
        MOVEA.L   (A2),A1
        MOVE.L    A1,D1
        MOVEQ     #0,D2
        BSR.W     CHECKLOAD_CONT_10
        BMI.S     NEWMAP_ERR
        MOVEQ     #16,D1
        MOVE.L    4(A1),D2
        ADD.L     D1,D2
        MOVE.L    $C(A1),D4
        MOVE.L    D4,D0
        MOVEA.L   A2,A0
        _SetHandleSize
        MOVE.W    D0,($0A60).W
        BNE.S     NEWMAP_ERR
        MOVEA.L   (A2),A1
        MOVE.L    D4,D0
        SUB.L     D1,D0
        ADD.L     A1,D1
        BSR.W     CHECKLOAD_CONT_10
        BMI.S     NEWMAP_ERR
        CLR.L     $10(A1)
        MOVE.W    D6,$14(A1)
        MOVEQ     #1,D0
        RTS
NEWMAP_ERR:
        BSR.W     CHECKLOAD_CONT_9
        _Close
NEWMAP_ERR_2:
        MOVEA.L   A2,A0
        _DisposHandle
NEWMAP_ERR_3:
        MOVEQ     #-1,D6
        MOVEQ     #-1,D0
        RTS
RsrcZoneInit:
        BSR.W     RESMGR_PROLOG
        TST.W     ($0A58).W
        BMI.S     RSRCZONEINIT_EXIT
        BSR.S     RSRCZONEINIT_NEXT
        BSR.W     RETURNS_21
        BSR.W     RETURNS_24
        BMI.S     RSRCZONEINIT_EXIT
RSRCZONEINIT_HANDLE_LOOP:
        BTST.B    #6,4(A2)
        BNE.S     RSRCZONEINIT_HANDLE_NEXT
        CLR.L     8(A2)
RSRCZONEINIT_HANDLE_NEXT:
        BSR.W     RETURNS_28
        BPL.S     RSRCZONEINIT_HANDLE_LOOP
RSRCZONEINIT_EXIT:
        BRA.W     CMP_WRITE_MAP_CONT_15
RSRCZONEINIT_NEXT:
        MOVEA.L   ($0A50).W,A0
        CMPA.L    ($0A54).W,A0
        BEQ.S     OPENRES_FORK_EXIT
        MOVEA.L   (A0),A0
        MOVE.W    $14(A0),-(SP)
        _CloseResFile
        BRA.S     RSRCZONEINIT_NEXT
OPENRES_FORK:
        MOVE.L    A1,$12(A0)
        CLR.W     $1A(A0)
        CLR.L     $1C(A0)
        CLR.W     $16(A0)
        _OpenRF
        MOVE.W    $18(A0),D6
        MOVE.W    D0,($0A60).W
OPENRES_FORK_EXIT:
        RTS
CreateResFile:
        BSR.W     RESMGR_PROLOG
        MOVEA.L   (A0),A1
        BSR.W     CHECKLOAD_CONT_9
        BSR.S     OPENRES_FORK
        BEQ.S     CREATERES_CHKEOF
        CMPI.W    #$FFD5,D0
        BNE.S     CREATERES_CHKEOF_CONT
        _Create
        BSR.S     OPENRES_FORK
        BMI.S     CREATERES_CHKEOF_CONT
CREATERES_CHKEOF:
        _GetEOF
        MOVE.W    #$FFD0,($0A60).W
        TST.L     $1C(A0)
        BNE.S     CREATERES_CHKEOF_SKIP
        MOVEQ     #16,D0
        LEA       RESOURCE_MAP(PC),A1
        MOVE.L    A1,D1
        BSR.W     CHECKLOAD_CONT_11
        MOVEQ     #30,D0
        MOVEQ     #64,D2
        ASL.W     #2,D2
        BSR.W     CHECKLOAD_EMPTY_2
CREATERES_CHKEOF_SKIP:
        _Close
CREATERES_CHKEOF_CONT:
        BRA.S     CREATERES_CHKEOF_ERR
OpenResFile:
        BSR.W     RESMGR_PROLOG
        MOVEA.L   (A0),A1
        BSR.W     NewMap
        MOVE.W    D6,$C(A6)
        BMI.S     CREATERES_CHKEOF_ERR
        MOVE.W    D6,($0A5A).W
        TST.W     D0
        BEQ.S     CREATERES_CHKEOF_ERR
        MOVE.L    ($0A50).W,$10(A1)
        MOVE.L    A2,($0A50).W
        BSR.W     INITRES_LOADALL
CREATERES_CHKEOF_ERR:
        BRA.W     RESMGR_EXIT_5
UseResFile:
        BSR.S     STDMAPENTRY
        MOVE.W    D6,($0A5A).W
        BRA.S     STDMAPENTRY_CONT
GetResFileAttrs:
        BSR.S     STDMAPENTRY
        MOVE.B    $16(A3),$B(A6)
        BRA.S     STDMAPENTRY_CONT
SetResFileAttrs:
        BSR.W     RESMGR_PROLOG
        MOVE.W    $A(A6),D6
        BSR.W     RESMGR_CONT
        BMI.S     CREATERES_CHKEOF_SKIP_2
        MOVE.B    9(A6),$16(A3)
CREATERES_CHKEOF_SKIP_2:
        BRA.S     CREATERES_CHKEOF_ERR
STDMAPENTRY:
        MOVE.L    (SP)+,D0
        BSR.W     RESMGR_PROLOG
        MOVE.L    D0,-(SP)
        MOVE.W    (A0),D6
        BSR.W     RESMGR_CONT
        BMI.S     STDMAPENTRY_ERR_2
        RTS
STDMAPENTRY_ERR_2:
        ADDQ.W    #4,SP
        MOVE.W    #$FF3F,($0A60).W
STDMAPENTRY_CONT:
        BRA.W     CMP_WRITE_MAP_SKIP
STDMAPENTRY_CONT_2:
        MOVEQ     #-1,D0
        BRA.S     FINDNEXT_ENTER
STDMAPENTRY_CONT_3:
        MOVE.L    4(A2),D0
        AND.L     Lo3Bytes,D0
FINDNEXT_ENTER:
        MOVEM.L   D2-D7/A3-A4,-(SP)
        MOVE.L    D0,D2
        BSR.W     RETURNS_24
        BMI.S     FINDNEXT_RTS
        LEA       MinusOne,A0
        SUBQ.L    #4,A0
        MOVE.L    A0,D6
        MOVEQ     #-1,D7
        LSR.L     #$1,D7
FINDNEXT_LOOP:
        TST.B     4(A2)
        BMI.S     STDMAPENTRY_SKIP
        MOVE.L    4(A2),D0
        AND.L     Lo3Bytes,D0
        CMP.L     D0,D2
        BGE.S     STDMAPENTRY_SKIP
        CMP.L     D0,D7
        BLE.S     STDMAPENTRY_SKIP
        MOVE.L    D0,D7
        MOVE.L    A2,D6
STDMAPENTRY_SKIP:
        BSR.W     RETURNS_28
        BPL.S     FINDNEXT_LOOP
FINDNEXT_DONE:
        MOVEA.L   D6,A2
        MOVE.L    D7,D0
        MOVE.L    4(A2),D7
        AND.L     Lo3Bytes,D7
        CMP.L     D0,D7
FINDNEXT_RTS:
        MOVEM.L   (SP)+,D2-D7/A3-A4
        RTS
FINDNEXT_OFS:
        MOVEM.L   D7/A0-A2,-(SP)
        MOVE.L    4(A2),D0
        AND.L     Lo3Bytes,D0
        MOVE.L    D0,D7
        BSR.S     STDMAPENTRY_CONT_3
        BPL.S     FINDNEXT_OFS_LO
        MOVEA.L   (A4),A0
        MOVE.L    4(A0),D0
        SUB.L     D7,D0
        SUB.L     (A0),D0
        MOVEQ     #-1,D7
        BRA.S     FINDNEXT_OFS_RTS
FINDNEXT_OFS_LO:
        SUB.L     D7,D0
FINDNEXT_OFS_RTS:
        MOVEM.L   (SP)+,D7/A0-A2
        RTS
UpdateResFIle:
UpdateResFile:
        BSR.W     STDMAPENTRY
        BSR.W     CHECKLOAD_OK_4
        BNE.W     CMP_WRITE_MAP_SKIP
        BSR.W     STDMAPENTRY_CONT_2
        BMI.S     UPDRES_CHECK_COMPACT
UPDRES_WRITE_LOOP:
        BTST.B    #1,4(A2)
        BEQ.S     UPDRES_WRITE_NEXT
        BSR.W     CHECKLOAD_CONT_8
UPDRES_WRITE_NEXT:
        BSR.W     STDMAPENTRY_CONT_3
        BEQ.S     UPDRES_WRITE_LOOP
UPDRES_CHECK_COMPACT:
        BCLR.B    #6,$16(A3)
        BEQ.S     CMP_WRITE_MAP
        ST.B      ($0A5E).W
        BSR.W     STDMAPENTRY_CONT_2
        BNE.S     UPDRES_FIXUP
        MOVE.L    D0,D7
        NEG.L     D7
UPDRES_ADJ_LOOP:
        TST.L     D7
        BEQ.S     UPDRES_ADJ_NEXT
        BSR.W     RETURNS_28_CONT
        LEA       4(A2),A0
        MOVE.B    (A0),D0
        CLR.B     (A0)
        ADD.L     D7,(A0)
        MOVE.B    D0,(A0)
        BSR.W     CHECKLOAD_CONT_8
UPDRES_ADJ_NEXT:
        BSR.S     FINDNEXT_OFS
        BMI.S     UPDRES_FIXUP
        MOVE.L    D0,D7
        NEG.L     D7
        BSR.W     CHECKLOAD_CONT_5
        ADDQ.L    #4,D0
        ADD.L     D0,D7
        BSR.W     STDMAPENTRY_CONT_3
        BRA.S     UPDRES_ADJ_LOOP
UPDRES_FIXUP:
        ADD.L     D7,8(A3)
CMP_WRITE_MAP:
        BCLR.B    #5,$16(A3)
        BEQ.S     CMP_WRITE_MAP_SKIP
        MOVE.L    8(A3),D2
        ADD.L     (A3),D2
        MOVE.L    D2,4(A3)
        MOVE.L    $C(A3),D0
        MOVE.L    A3,D1
        BSR.W     CHECKLOAD_EMPTY_2
        MOVEQ     #16,D0
        BSR.W     CHECKLOAD_CONT_11
        BSR.W     CHECKLOAD_OK_3
CMP_WRITE_MAP_SKIP:
        MOVEQ     #2,D0
        BRA.W     RESMGR_EPILOG
CloseResFile:
        TST.W     4(SP)
        BNE.S     CMP_WRITE_MAP_CONT
        BSR.W     RSRCZONEINIT_NEXT
CMP_WRITE_MAP_CONT:
        BSR.W     STDMAPENTRY
        MOVE.W    D6,-(SP)
        _UpdateResFile
        BSR.W     RETURNS_24
CMP_WRITE_MAP_CONT_2:
        TST.B     4(A2)
        BMI.S     CMP_WRITE_MAP_CONT_3
        MOVE.L    8(A2),D0
        BEQ.S     CMP_WRITE_MAP_CONT_3
        MOVE.L    D0,-(SP)
        _ReleaseResource
CMP_WRITE_MAP_CONT_3:
        BSR.W     RETURNS_28
        BPL.S     CMP_WRITE_MAP_CONT_2
        BSR.W     RESMGR_CONT
        MOVEA.L   $10(A3),A0
        TST.L     D0
        BNE.S     CMP_WRITE_MAP_OK
        MOVE.L    A0,($0A50).W
        BRA.S     CMP_WRITE_MAP_CONT_4
CMP_WRITE_MAP_OK:
        MOVEA.L   D0,A1
        MOVEA.L   (A1),A1
        MOVE.L    A0,$10(A1)
CMP_WRITE_MAP_CONT_4:
        CMPA.L    ($0A54).W,A4
        BNE.S     CMP_WRITE_MAP_CONT_5
        LEA       ($0A50).W,A0
        CLR.L     (A0)+
        CLR.L     (A0)+
        ST.B      (A0)+
        ST.B      (A0)+
        BRA.S     CMP_WRITE_MAP_NO
CMP_WRITE_MAP_CONT_5:
        CMP.W     ($0A5A).W,D6
        BNE.S     CMP_WRITE_MAP_NO
        MOVEA.L   (A0),A0
        MOVE.W    $14(A0),($0A5A).W
CMP_WRITE_MAP_NO:
        BSR.W     CHECKLOAD_CONT_9
        _Close
        MOVE.W    D0,($0A60).W
        MOVEA.L   A4,A0
        _DisposHandle
        BRA.S     CMP_WRITE_MAP_SKIP
SetResPurge:
        MOVEA.L   ApplZone,A0
        MOVE.L    (SP)+,D0
        TST.B     (SP)+
        PEA       CMP_WRITE_MAP_CONT_7(PC)
        BNE.S     CMP_WRITE_MAP_CONT_6
        CLR.L     (SP)
CMP_WRITE_MAP_CONT_6:
        MOVE.L    (SP)+,$28(A0)
        MOVE.L    D0,-(SP)
        RTS
CMP_WRITE_MAP_CONT_7:
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0
        BTST.B    #5,(A0)
        BEQ.S     CMP_WRITE_MAP_CONT_8
        MOVE.L    A0,-(SP)
        _WriteResource
CMP_WRITE_MAP_CONT_8:
        JMP       (A1)
SetResLoad:
        MOVEA.L   (SP)+,A0
        MOVE.B    (SP)+,($0A5E).W
        JMP       (A0)
CountResources:
        BSR.W     RESMGR_PROLOG
        MOVE.L    (A0),D1
        MOVEQ     #0,D7
        BSR.S     CMP_WRITE_MAP_CONT_9
        NEG.W     D7
        MOVE.W    D7,$C(A6)
        BRA.W     RESMGR_EXIT_5
CMP_WRITE_MAP_CONT_9:
        BSR.W     RETURNS_20
CMP_WRITE_MAP_CONT_10:
        MOVE.L    D1,D3
        BSR.W     RETURNS_26
        BMI.S     CMP_WRITE_MAP_CONT_12
        BSR.W     RETURNS_27
CMP_WRITE_MAP_CONT_11:
        TST.B     4(A2)
        BMI.S     GETINDRES_SCAN_SKIP
        SUBQ.W    #1,D7
        BEQ.S     CMP_WRITE_MAP_CONT_13
GETINDRES_SCAN_SKIP:
        BSR.W     RETURNS_28
        BEQ.S     CMP_WRITE_MAP_CONT_11
CMP_WRITE_MAP_CONT_12:
        BSR.W     RESMGR_NEXT_2
        BEQ.S     CMP_WRITE_MAP_CONT_10
CMP_WRITE_MAP_CONT_13:
        RTS
GetIndResource:
        BSR.W     RESMGR_PROLOG
        MOVE.W    (A0)+,D7
        BLE.S     CMP_WRITE_MAP_OK_2
        MOVE.L    (A0)+,D1
        CLR.L     (A0)+
        BSR.S     CMP_WRITE_MAP_CONT_9
        BMI.S     CMP_WRITE_MAP_OK_2
CMP_WRITE_MAP_CONT_14:
        BSR.W     RETURNS_28_CONT
        MOVE.L    A0,$E(A6)
CMP_WRITE_MAP_OK_2:
        MOVEQ     #6,D0
        BRA.S     CMP_WRITE_MAP_CONT_16
CountTypes:
        BSR.W     RESMGR_PROLOG
        BSR.S     CMP_WRITE_MAP_CONT_17
        UNLK      A6
        MOVE.W    D7,8(A6)
CMP_WRITE_MAP_CONT_15:
        MOVEQ     #0,D0
CMP_WRITE_MAP_CONT_16:
        BRA.W     RESMGR_EPILOG
CMP_WRITE_MAP_CONT_17:
        MOVEA.L   (SP)+,A0
        LINK.W    A6,#0
        MOVEQ     #0,D7
        BSR.W     RETURNS_20
CMP_WRITE_MAP_FOUND:
        BSR.W     RETURNS_23
        BMI.S     CNTTYPE_NEXT_MAP
CNTTYPE_ENTRY_LP:
        MOVE.L    (A2),D3
        MOVEA.L   SP,A1
        MOVE.W    D7,D0
        SUBQ.W    #1,D0
        BMI.S     CNTTYPE_ENTRY_LP_NO
CNTTYPE_ENTRY_LP_LOOP:
        CMP.L     (A1)+,D3
        BEQ.S     CNTTYPE_ENTRY_LP_CONT
        DBF       D0,CNTTYPE_ENTRY_LP_LOOP
CNTTYPE_ENTRY_LP_NO:
        MOVE.L    D3,-(SP)
        ADDQ.W    #1,D7
CNTTYPE_ENTRY_LP_CONT:
        ADDQ.L    #8,A2
        DBF       D5,CNTTYPE_ENTRY_LP
CNTTYPE_NEXT_MAP:
        BSR.W     RESMGR_NEXT_2
        BEQ.S     CMP_WRITE_MAP_FOUND
        JMP       (A0)
GetIndType:
        BSR.W     RESMGR_PROLOG
        MOVE.W    (A0)+,D2
        MOVE.L    (A0),D1
        BSR.S     CMP_WRITE_MAP_CONT_17
        MOVEA.L   D1,A0
        CLR.L     (A0)
        SUBQ.W    #1,D2
        BMI.S     CNTTYPE_ENTRY_LP_EXIT
        CMP.W     D2,D7
        BLE.S     CNTTYPE_ENTRY_LP_EXIT
        ASL.W     #2,D2
        MOVE.L    0(SP,D2.W),(A0)
CNTTYPE_ENTRY_LP_EXIT:
        UNLK      A6
        BRA.S     CMP_WRITE_MAP_OK_2
UniqueID:
        BSR.W     RESMGR_PROLOG
        MOVE.W    ($016C).W,D7
UNIQID_RETRY:
        BSR.W     RETURNS_20
        SUBQ.W    #2,SP
        _Random
        ADD.W     (SP)+,D7
        ANDI.W    #$7FFF,D7
        MOVE.L    8(A6),D3
        MOVE.W    D7,D2
UNIQID_CHECK:
        BSR.W     RETURNS_26
        BMI.S     UNIQID_NEXTMAP
        BSR.W     RETURNS_27
        BSR.W     RESMGR_LOOP_4
        BEQ.S     UNIQID_RETRY
UNIQID_NEXTMAP:
        BSR.W     RESMGR_NEXT_2
        BEQ.S     UNIQID_CHECK
        MOVE.W    D2,$C(A6)
        BRA.W     RESMGR_EXIT_5
GetResource:
        BSR.W     RESMGR_PROLOG
        BSR.W     RETURNS_21
        MOVE.W    (A0)+,D2
        MOVE.L    (A0)+,D3
        CLR.L     (A0)
GETRES_FIND_TYPE:
        BSR.W     RETURNS_26
        BMI.S     GETRES_NEXTMAP
        BSR.W     RETURNS_27
        BSR.W     RESMGR_LOOP_4
        BEQ.W     CMP_WRITE_MAP_CONT_14
GETRES_NEXTMAP:
        BSR.W     RESMGR_NEXT_2
        BEQ.S     GETRES_FIND_TYPE
        BRA.W     CMP_WRITE_MAP_OK_2
GetNamedResource:
        BSR.W     RESMGR_PROLOG
        BSR.S     RETURNS_21
        MOVEA.L   (A0),A1
        CLR.L     $10(A6)
GETNAMED_LOOP:
        MOVE.L    $C(A6),D3
        BSR.W     RETURNS_26
        BMI.S     RESMGR_NEXT
        BSR.W     RETURNS_27
GETNAMED_CMP_NAME:
        BSR.W     RESMGR_CONT_16
        BMI.S     RESMGR_SKIP
        MOVEQ     #0,D0
        MOVE.B    (A0)+,D0
        SWAP      D0
        MOVE.B    (A1)+,D0
        _CmpString
        SUBQ.W    #1,A1
        BEQ.S     GETNAMED_FOUND
RESMGR_SKIP:
        BSR.W     RETURNS_28
        BEQ.S     GETNAMED_CMP_NAME
RESMGR_NEXT:
        BSR.S     RESMGR_NEXT_2
        BEQ.S     GETNAMED_LOOP
        BRA.S     GETNAMED_EXIT
GETNAMED_FOUND:
        BSR.W     RETURNS_28_CONT
        MOVE.L    A0,$10(A6)
GETNAMED_EXIT:
        MOVEQ     #8,D0
        BRA.W     RESMGR_EPILOG
RETURNS_20:
        MOVEA.L   ($0A50).W,A4
        MOVEA.L   (A4),A3
        MOVE.W    $14(A3),D6
        BRA.S     RESMGR_LOOP_CONT
RETURNS_21:
        MOVE.W    ($0A5A).W,D6
RESMGR_CONT:
        TST.W     D6
        BMI.W     RESMGR_ERR
        BNE.S     RESMGR_CONT_2
        MOVE.W    ($0A58).W,D6
RESMGR_CONT_2:
        MOVEA.L   ($0A50).W,A4
        MOVEQ     #0,D0
        BRA.S     RESMGR_LOOP
RESMGR_FOUND_2:
        MOVE.L    $10(A3),D0
        BEQ.W     RESMGR_ERR
        EXG       D0,A4
RESMGR_LOOP:
        MOVEA.L   (A4),A3
        CMP.W     $14(A3),D6
        BNE.S     RESMGR_FOUND_2
RESMGR_LOOP_CONT:
        MOVEA.L   A3,A2
        RTS
RESMGR_NEXT_2:
        MOVEA.L   (A4),A3
        MOVEA.L   $10(A3),A4
        MOVE.L    A4,D0
        BEQ.S     RESMGR_ERR
        MOVEA.L   (A4),A3
        MOVE.W    $14(A3),D6
        BRA.S     RESMGR_EXIT_3
RETURNS_23:
        MOVEA.L   (A4),A3
        ADDA.W    $18(A3),A3
        MOVEA.L   A3,A2
        MOVE.W    (A2)+,D5
        RTS
RETURNS_24:
        BSR.S     RETURNS_23
        MOVE.L    (A2),D3
        BSR.S     RETURNS_27
        TST.W     D5
        RTS
RESMGR_LOOP_4:
        CMP.W     (A2),D2
        BEQ.S     RESMGR_EXIT_3
        ADDA.W    #$000C,A2
        DBF       D4,RESMGR_LOOP_4
        BRA.S     RESMGR_ERR
RETURNS_26:
        BSR.S     RETURNS_23
        BMI.S     RESMGR_ERR
RESMGR_LOOP_5:
        CMP.L     (A2),D3
        BEQ.S     RESMGR_EXIT_3
        ADDQ.W    #8,A2
        DBF       D5,RESMGR_LOOP_5
        BRA.S     RESMGR_ERR
RETURNS_27:
        MOVE.W    4(A2),D4
        MOVEA.W   6(A2),A2
        ADDA.L    A3,A2
        RTS
RESMGR_EXIT_3:
        MOVEQ     #0,D0
        RTS
RESMGR_PROLOG:
        CLR.W     ($0A60).W
        MOVEA.L   (SP)+,A0
        LINK.W    A6,#-$32
        MOVEM.L   D1-D7/A1-A4,-(SP)
        MOVE.L    A0,-(SP)
        LEA       8(A6),A0
        RTS
RESMGR_EPILOG:
        MOVEM.L   (SP)+,D1-D7/A1-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.L    D0,SP
        MOVE.L    A0,-(SP)
        MOVE.W    ($0A60).W,D0
        BEQ.S     RESMGR_EPILOG_RTS
        MOVE.L    ($0AF2).W,-(SP)
        BNE.S     RESMGR_EPILOG_RTS
        ADDQ.W    #4,SP
RESMGR_EPILOG_RTS:
        RTS
RESMGR_ERR:
        MOVEQ     #-1,D0
        RTS
RETURNS_24_CONT_4:
        BSR.S     RESMGR_CONT_12
        BMI.S     RESMGR_ERR
        CMP.W     ($0A58).W,D6
        BNE.S     RESMGR_ERR
        MOVE.W    (A2),D2
        BSR.W     RETURNS_21
        BSR.S     RETURNS_26
        BMI.S     RESMGR_ERR
        BSR.S     RETURNS_27
RETURNS_24_CONT_5:
        TST.B     4(A2)
        BPL.S     RETURNS_24_CONT_6
        CMP.W     8(A2),D2
        BEQ.S     RESMGR_EXIT_3
RETURNS_24_CONT_6:
        BSR.S     RETURNS_28
        BEQ.S     RETURNS_24_CONT_5
        BRA.S     RESMGR_ERR
RESMGR_CONT_12:
        MOVE.L    A1,D0
        BEQ.S     RESMGR_ERR
        BSR.W     RETURNS_20
RESMGR_CONT_13:
        BSR.W     RETURNS_24
        BMI.S     RESMGR_EMPTY
FINDRES_HANDLE_LOOP:
        TST.B     4(A2)
        BMI.S     FINDRES_HANDLE_NEXT
        CMPA.L    8(A2),A1
        BEQ.S     RESMGR_EXIT_3
FINDRES_HANDLE_NEXT:
        BSR.S     RETURNS_28
        BPL.S     FINDRES_HANDLE_LOOP
RESMGR_EMPTY:
        BSR.W     RESMGR_NEXT_2
        BEQ.S     RESMGR_CONT_13
        BRA.S     RESMGR_ERR
RESMGR_CONT_16:
        MOVE.W    2(A2),D0
        BMI.S     RESMGR_CONT_16_EXIT
        MOVEA.L   (A4),A0
        ADDA.W    $1A(A0),A0
        ADDA.W    D0,A0
        BRA.W     RESMGR_EXIT_3
RESMGR_CONT_16_EXIT:
        LEA       RESOURCE_MAP(PC),A0
        BRA.S     RESMGR_ERR
RETURNS_28:
        ADDA.W    #$000C,A2
        SUBQ.W    #1,D4
        BPL.W     RESMGR_EXIT_3
        SUBQ.W    #1,D5
        BMI.S     RESMGR_ERR
        MOVE.W    (A3),D0
        SUB.W     D5,D0
        ASL.W     #3,D0
        MOVE.L    2(A3,D0.W),D3
        MOVE.W    6(A3,D0.W),D4
        MOVEQ     #1,D0
        RTS
RETURNS_28_CONT:
        MOVE.B    4(A2),D1
        BPL.S     RETURNS_28_CONT_3
        BSR.S     RETURNS_28_NO
        ADDQ.W    #8,A2
        MOVE.W    (A2),D1
        BSR.S     RESMGR_CONT_16
        BMI.S     RETURNS_28_CONT_2
        SUBQ.W    #4,SP
        MOVE.L    D3,-(SP)
        MOVE.L    A0,-(SP)
        _GetNamedResource
        MOVEA.L   (SP)+,A0
        MOVE.L    A0,D0
        BNE.S     RETURNS_28_NO
RETURNS_28_CONT_2:
        SUBQ.W    #4,SP
        MOVE.L    D3,-(SP)
        MOVE.W    D1,-(SP)
        _GetResource
        MOVEA.L   (SP)+,A0
RETURNS_28_NO:
        MOVE.W    ($0A5A).W,D0
        MOVE.W    ($0A58).W,($0A5A).W
        MOVE.W    D0,($0A58).W
        RTS
RETURNS_28_CONT_3:
        MOVE.L    TheZone,-(SP)
        BTST.B    #6,D1
        BEQ.S     CHECKLOAD_NO
        MOVE.L    SysZone,TheZone
CHECKLOAD_NO:
        MOVEA.L   8(A2),A0
        SUBA.L    (A4),A3
        TST.B     ($0A5E).W
        BEQ.S     CHECKLOAD_CONT_2_EMPTY
        MOVE.L    A0,D0
        BNE.S     CHECKLOAD_OK
        BSR.S     CHECKLOAD_NO_CONT
        _NewHandle
        BEQ.S     CHECKLOAD_CONT_2
        BRA.S     CHECKLOAD_CONT_2_ERR
CHECKLOAD_NO_CONT:
        BSR.S     CHECKLOAD_CONT_5
        SUBA.L    (A4),A2
        BTST.B    #4,D1
        BEQ.S     CHECKLOAD_NO_CONT_2
        MOVE.L    D0,D2
        _ResrvMem
        MOVE.L    D2,D0
CHECKLOAD_NO_CONT_2:
        RTS
CHECKLOAD_OK:
        TST.L     (A0)
        BNE.S     CHECKLOAD_CONT_2_NO
        BSR.S     CHECKLOAD_NO_CONT
        _ReallocHandle
        BMI.S     CHECKLOAD_CONT_2_ERR
CHECKLOAD_CONT_2:
        ADDA.L    (A4),A2
        MOVE.L    A0,8(A2)
        BSR.S     CHECKLOAD_CONT_6
        BSR.S     CHECKLOAD_SKIP_2_CONT
        MOVE.W    ($0A60).W,D0
        BEQ.S     CHECKLOAD_CONT_2_NO
        SUBA.L    (A4),A2
CHECKLOAD_CONT_2_ERR:
        MOVE.W    D0,($0A60).W
        SUBA.L    A0,A0
        BRA.S     CHECKLOAD_CONT_2_CONT
CHECKLOAD_CONT_2_EMPTY:
        MOVE.L    A0,D0
        BNE.S     CHECKLOAD_CONT_2_NO
        SUBA.L    (A4),A2
        MOVEQ     #4,D0
        _NewHandle
        _EmptyHandle
CHECKLOAD_CONT_2_CONT:
        ADDA.L    (A4),A2
CHECKLOAD_CONT_2_NO:
        MOVE.L    A0,D0
        BEQ.S     CHECKLOAD_SKIP_2
        MOVE.L    A0,8(A2)
CHECKLOAD_SKIP_2:
        ADDA.L    (A4),A3
        MOVE.L    (SP)+,TheZone
        RTS
CHECKLOAD_SKIP_2_CONT:
        LSL.B     #3,D1
        BPL.S     CHECKLOAD_SKIP_2_NO
        MOVEQ     #-127,D1
        BRA.S     CHECKLOAD_CONT_4
CHECKLOAD_SKIP_2_NO:
        MOVEQ     #-128,D1
CHECKLOAD_CONT_4:
        ROXR.B    #2,D1
        ANDI.B    #$1F,(A0)
        OR.B      D1,(A0)
        RTS
CHECKLOAD_CONT_5:
        MOVEM.L   D1-D2/A0-A1,-(SP)
        BSR.S     CHECKLOAD_CONT_7
        SUBQ.L    #4,SP
        MOVE.L    SP,D1
        MOVEQ     #4,D0
        BSR.S     CHECKLOAD_CONT_10
        MOVE.L    (SP)+,D0
        MOVEM.L   (SP)+,D1-D2/A0-A1
        RTS
CHECKLOAD_CONT_6:
        MOVEM.L   D0-D2/A0-A1,-(SP)
        BSR.S     CHECKLOAD_CONT_7
        BSR.S     CHECKLOAD_CONT_5
        ADDQ.L    #4,D2
        MOVE.L    (A1),D1
        BSR.S     CHECKLOAD_CONT_10
CHECKLOAD_EXIT_2:
        MOVEM.L   (SP)+,D0-D2/A0-A1
        RTS
CHECKLOAD_CONT_7:
        ANDI.B    #$FD,4(A2)
        MOVEA.L   (A4),A0
        MOVE.L    4(A2),D2
        AND.L     Lo3Bytes,D2
        ADD.L     (A0),D2
        MOVEA.L   8(A2),A1
        RTS
CHECKLOAD_CONT_8:
        MOVEM.L   D0-D2/A0-A1,-(SP)
        BSR.S     CHECKLOAD_CONT_7
        MOVEA.L   A1,A0
        _GetHandleSize
        BPL.S     CHECKLOAD_OK_2
        MOVEQ     #0,D0
CHECKLOAD_OK_2:
        MOVE.L    D0,-(SP)
        MOVE.L    SP,D1
        MOVEQ     #4,D0
        BSR.S     CHECKLOAD_EMPTY_2
        ADDQ.L    #4,D2
        MOVE.L    (A1),D1
        MOVE.L    (SP)+,D0
        BSR.S     CHECKLOAD_EMPTY_2
        BRA.S     CHECKLOAD_EXIT_2
CHECKLOAD_CONT_9:
        LEA       -$1A(A6),A0
        MOVE.W    D6,(A0)+
        ADDQ.W    #6,A0
        MOVE.L    D1,(A0)+
        MOVE.L    D0,(A0)+
        ADDQ.W    #4,A0
        MOVE.W    #1,(A0)+
        MOVE.L    D2,(A0)+
        LEA       -$32(A6),A0
        RTS
CHECKLOAD_CONT_10:
        MOVEM.L   D0/A0-A1,-(SP)
        BSR.S     CHECKLOAD_CONT_9
        _Read
        BRA.S     CHECKLOAD_ERR_3
CHECKLOAD_CONT_11:
        MOVEQ     #0,D2
CHECKLOAD_EMPTY_2:
        MOVEM.L   D0/A0-A1,-(SP)
        BSR.S     CHECKLOAD_CONT_9
        _Write
CHECKLOAD_ERR_3:
        MOVE.W    D0,($0A60).W
CHECKLOAD_EXIT_3:
        MOVEM.L   (SP)+,D0/A0-A1
        RTS
CHECKLOAD_OK_3:
        MOVEM.L   D0/A0-A1,-(SP)
        BSR.S     CHECKLOAD_OK_4
        BNE.S     CHECKLOAD_EXIT_3
        BSR.S     CHECKLOAD_CONT_9
        MOVEA.L   (A4),A1
        MOVE.L    4(A1),D0
        ADD.L     $C(A1),D0
        MOVE.L    D0,$1C(A0)
        _SetEOF
        BRA.S     CHECKLOAD_ERR_3
CHECKLOAD_CONT_9_CONT_5:
        BSR.S     CHECKLOAD_CONT_14
        BSR.W     FINDNEXT_OFS
        BPL.S     CHECKLOAD_CONT_9_CONT_8
        SUB.L     D0,D1
        BLE.S     CHECKLOAD_CONT_9_CONT_11
        BSR.S     CHECKLOAD_CONT_9_CONT_7
        BRA.S     CHECKLOAD_CONT_9_CONT_10
CHECKLOAD_CONT_14:
        MOVEA.L   8(A2),A0
        _GetHandleSize
        ADDQ.W    #4,D0
        MOVE.L    D0,D1
        RTS
CHECKLOAD_CONT_9_CONT_7:
        MOVEA.L   (A4),A0
        ADDQ.L    #4,A0
        ADD.L     D1,(A0)+
        MOVE.L    (A0),D0
        ADD.L     D1,(A0)
        SUBQ.L    #8,A0
        RTS
CHECKLOAD_CONT_9_CONT_8:
        CMP.L     D0,D1
        BLE.S     CHECKLOAD_CONT_9_CONT_11
        MOVEA.L   (A4),A0
        BSET.B    #6,$16(A0)
CHECKLOAD_CONT_9_CONT_9:
        BSR.S     CHECKLOAD_CONT_14
        BSR.S     CHECKLOAD_CONT_9_CONT_7
        MOVE.B    4(A2),-(SP)
        MOVE.L    D0,4(A2)
        MOVE.B    (SP)+,4(A2)
CHECKLOAD_CONT_9_CONT_10:
        BSET.B    #5,$16(A0)
CHECKLOAD_CONT_9_CONT_11:
        BRA.S     CHECKLOAD_OK_3
CHECKLOAD_OK_4:
        MOVEA.L   (A4),A0
        BTST.B    #7,$16(A0)
        RTS
CHECKLOAD_OK_4_CONT:
        MOVEM.L   D0-D2/A0-A1,-(SP)
        SUBA.L    (A4),A3
        SUBA.L    (A4),A2
        MOVEQ     #70,D1
        ASL.W     #2,D1
        MOVEA.L   A4,A0
        _GetHandleSize
        MOVE.L    D0,D2
        ADD.L     D1,D0
        _SetHandleSize
        EXG       D0,D2
        _SetHandleSize
        TST.W     D2
        BMI.S     CHECKLOAD_SKIP_3_CONT
        BSR.S     CHECKLOAD_OK_4
        BNE.S     CHECKLOAD_SKIP_3_CONT
        MOVE.L    A1,D0
        BEQ.S     CHECKLOAD_SKIP_3
        MOVEA.L   A1,A0
        _GetHandleSize
        MOVE.L    D0,D2
        BMI.S     CHECKLOAD_SKIP_3_CONT
        ADD.L     D0,D1
CHECKLOAD_SKIP_3:
        BSR.W     CHECKLOAD_CONT_9
        LEA       $1C(A0),A1
        _GetEOF
        MOVE.L    (A1),D2
        ADD.L     D1,(A1)
        _SetEOF
        EXG       D0,D2
        MOVE.L    D0,(A1)
        _SetEOF
CHECKLOAD_SKIP_3_CONT:
        MOVE.W    D2,($0A60).W
        ADDA.L    (A4),A3
        ADDA.L    (A4),A2
        MOVEM.L   (SP)+,D0-D2/A0-A1
        RTS
LoadResource:
        MOVEM.L   D0/A0,-(SP)
        PEA       LOADRESOURCE_EXIT(PC)
        BSR.W     RESMGR_PROLOG
        MOVEA.L   $14(A6),A1
        TST.L     (A1)
        BNE.S     LOADRESOURCE_SKIP
        BSR.W     RESMGR_CONT_12
        BEQ.S     LOADRESOURCE_FOUND
        MOVE.W    #$FF40,($0A60).W
        BRA.S     LOADRESOURCE_SKIP
LOADRESOURCE_FOUND:
        MOVE.B    ($0A5E).W,-(SP)
        ST.B      ($0A5E).W
        BSR.W     RETURNS_28_CONT
        MOVE.B    (SP)+,($0A5E).W
LOADRESOURCE_SKIP:
        BRA.W     CMP_WRITE_MAP_CONT_15
LOADRESOURCE_EXIT:
        MOVEM.L   (SP)+,D0/A0
        MOVE.L    (SP)+,(SP)
        RTS
ReleaseResource:
        BSR.S     WRITERESOURCE_CONT_2
        BTST.B    #1,4(A2)
        BNE.S     RELEASERESOURCE_SKIP_2
        MOVEA.L   A1,A0
        _DisposHandle
        BRA.S     RELEASERESOURCE_SKIP
DetachResource:
        BSR.S     WRITERESOURCE_CONT_2
        BTST.B    #1,4(A2)
        BNE.S     RELEASERESOURCE_SKIP_2
        BCLR.B    #5,(A1)
RELEASERESOURCE_SKIP:
        CLR.L     8(A2)
RELEASERESOURCE_SKIP_2:
        BRA.S     CHANGEDRESOURCE_EPILOG
ChangedResource:
        BSR.S     WRITERESOURCE_CONT_2
        MOVE.B    (A1),D7
        BCLR.B    #6,(A1)
        BTST.B    #3,4(A2)
        BNE.S     CHANGEDRESOURCE_ERR
        BSR.W     CHECKLOAD_OK_4_CONT
        BMI.S     CHANGEDRESOURCE_ERR
        BSET.B    #1,4(A2)
        BSR.W     CHECKLOAD_CONT_9_CONT_5
CHANGEDRESOURCE_ERR:
        MOVE.B    D7,(A1)
CHANGEDRESOURCE_EPILOG:
        BRA.S     RESMGR_EXIT_5
WriteResource:
        BSR.S     WRITERESOURCE_CONT_2
        BSR.W     CHECKLOAD_OK_4
        BNE.S     WRITERESOURCE_SKIP
        BTST.B    #1,4(A2)
        BEQ.S     WRITERESOURCE_SKIP
        BSR.W     CHECKLOAD_CONT_8
WRITERESOURCE_SKIP:
        BRA.S     RESMGR_EXIT_5
WRITERESOURCE_CONT_2:
        MOVE.L    (SP)+,D0
        BSR.W     RESMGR_PROLOG
        MOVE.L    D0,-(SP)
        MOVEA.L   (A0),A1
        BSR.W     RESMGR_CONT_12
        BEQ.S     WRITERESOURCE_EXIT
        ADDQ.W    #4,SP
        MOVE.W    #$FF40,($0A60).W
        BRA.S     RESMGR_EXIT_5
HomeResFile:
        MOVE.W    MinusOne,8(SP)
        BSR.S     WRITERESOURCE_CONT_2
        CMP.W     ($0A58).W,D6
        BNE.S     HOMERESFILE_EXIT
        MOVEQ     #0,D6
HOMERESFILE_EXIT:
        MOVE.W    D6,$C(A6)
        BRA.S     RESMGR_EXIT_5
CurResFile:
        MOVE.W    ($0A5A).W,4(SP)
WRITERESOURCE_EXIT:
        RTS
GetResAttrs:
        BSR.W     RESMGR_PROLOG
        MOVEA.L   (A0),A1
        BSR.S     SETRESATTRS_CONT
        BMI.S     RESMGR_EXIT_5
        MOVE.B    4(A2),$D(A6)
RESMGR_EXIT_5:
        MOVEQ     #4,D0
        BRA.S     RESMGR_EXIT_TRAMP
SetResAttrs:
        BSR.W     RESMGR_PROLOG
        MOVEA.L   $A(A6),A1
        BSR.S     SETRESATTRS_CONT
        BMI.S     SETRESATTRS_SKIP
        MOVE.B    9(A6),4(A2)
SETRESATTRS_SKIP:
        BRA.W     CMP_WRITE_MAP_OK_2
SETRESATTRS_CONT:
        BSR.W     RETURNS_24_CONT_4
        BEQ.S     SETRESATTRS_CONT_EXIT
        BSR.W     RESMGR_CONT_12
        BEQ.S     SETRESATTRS_CONT_EXIT
        MOVE.W    #$FF40,($0A60).W
SETRESATTRS_CONT_EXIT:
        RTS
GetResInfo:
        BSR.W     RESMGR_PROLOG
        MOVEA.L   $14(A6),A1
        BSR.S     SETRESATTRS_CONT
        BEQ.S     GETRESINFO_EXIT
        LEA       MinusOne,A2
        MOVEQ     #0,D3
GETRESINFO_EXIT:
        LEA       $10(A6),A0
        MOVEA.L   (A0),A1
        MOVE.W    (A2),(A1)
        MOVEA.L   -(A0),A1
        MOVE.L    D3,(A1)
        MOVEA.L   -(A0),A1
        CLR.B     (A1)
        BSR.W     RESMGR_CONT_16
        BMI.S     GETRESINFO_DONE
        BSR.S     GETRESINFO_CONT
GETRESINFO_DONE:
        MOVEQ     #16,D0
RESMGR_EXIT_TRAMP:
        BRA.W     RESMGR_EPILOG
GETRESINFO_CONT:
        MOVEQ     #0,D0
        MOVE.B    (A0),D0
        ADDQ.L    #1,D0
        _BlockMove
        RTS
SetResInfo:
        BSR.W     RESMGR_PROLOG
        MOVEA.L   $E(A6),A1
        BSR.S     SETRESATTRS_CONT
        BMI.S     SETRESINFO_ERR
        BTST.B    #3,4(A2)
        BNE.S     SETRESINFO_ERR
        SUBA.L    A1,A1
        BSR.W     CHECKLOAD_OK_4_CONT
        BMI.S     SETRESINFO_ERR
        MOVE.W    $C(A6),(A2)
        MOVE.L    8(A6),D0
        BEQ.S     SETRESINFO_ERR
        MOVEA.L   D0,A0
        BSR.W     RMVERESOURCE_CONT_4_CONT
        BSR.W     RMVERESOURCE_EMPTY
SETRESINFO_ERR:
        MOVEQ     #10,D0
        BRA.S     RESMGR_EXIT_TRAMP
AddResource:
        BSR.W     RESMGR_PROLOG
        MOVE.W    #$FF3E,($0A60).W
        MOVEA.L   $12(A6),A1
        MOVE.L    A1,D0
        BEQ.S     ADDRESOURCE_ERR
        BSR.W     RESMGR_CONT_12
        BEQ.S     ADDRESOURCE_ERR
        BSR.W     RETURNS_21
        BSR.W     CHECKLOAD_OK_4_CONT
        BMI.S     ADDRESOURCE_ERR
        MOVE.L    $E(A6),D3
        BSR.S     ADDRESOURCE_CONT
        MOVE.W    $C(A6),(A2)+
        MOVE.W    MinusOne,(A2)+
        MOVE.L    #$2000000,(A2)+
        MOVEA.L   $12(A6),A0
        BSET.B    #5,(A0)
        MOVE.L    A0,(A2)
        SUBQ.L    #8,A2
        MOVEA.L   8(A6),A0
        BSR.W     RMVERESOURCE_EMPTY
        BSR.W     CHECKLOAD_CONT_9_CONT_9
ADDRESOURCE_ERR:
        MOVEQ     #14,D0
        BRA.W     RESMGR_EXIT_TRAMP
ADDRESOURCE_CONT:
        BSET.B    #5,$16(A3)
        BSR.W     RETURNS_26
        BEQ.S     ADDRESOURCE_CONT_2
        MOVEQ     #20,D0
        BSR.W     RMVERESOURCE_CONT
        BSR.W     RETURNS_23
        BMI.S     ADDRESOURCE_EMPTY
        BSR.W     RETURNS_27
ADDRESOURCE_EMPTY:
        MOVEA.L   A2,A3
        MOVEA.L   (A4),A2
        ADDA.W    $1A(A2),A2
        SUBA.W    #$0014,A2
        MOVEQ     #8,D0
        MOVEA.L   A3,A0
        MOVEA.L   A2,A1
        BSR.W     RMVERESOURCE_CONT_4
        MOVEA.L   (A4),A0
        ADDA.W    $18(A0),A0
        ADDQ.W    #1,(A0)
        MOVE.L    D3,(A3)+
        CLR.W     (A3)+
        SUBA.L    A0,A1
        MOVE.W    A1,(A3)
        ADDQ.L    #8,A2
        MOVE.W    (A0)+,D5
        BRA.S     ADDRESOURCE_LOOP
ADDRESOURCE_CONT_2:
        MOVEQ     #12,D0
        BSR.W     RMVERESOURCE_CONT
        MOVEA.L   (A4),A1
        ADDA.W    $1A(A1),A1
        SUBA.W    D0,A1
        BSR.W     RETURNS_26
        MOVE.L    A2,-(SP)
        ADDQ.W    #1,4(A2)
        MOVEA.W   6(A2),A2
        ADDA.L    A3,A2
        MOVEA.L   A2,A0
        MOVEQ     #12,D0
        BSR.W     RMVERESOURCE_CONT_4
        MOVEA.L   (SP)+,A0
        BRA.S     ADDRESOURCE_CONT_3
ADDRESOURCE_LOOP:
        ADD.W     D0,6(A0)
ADDRESOURCE_CONT_3:
        ADDQ.W    #8,A0
        DBF       D5,ADDRESOURCE_LOOP
        RTS
AddReference:
        BSR.W     RESMGR_PROLOG
        MOVE.W    #$FF3D,($0A60).W
        MOVE.W    ($0A5A).W,D0
        CMP.W     ($0A58).W,D0
        BEQ.S     ADDREFERENCE_ERR
        MOVEA.L   $E(A6),A1
        BSR.W     RETURNS_24_CONT_4
        BEQ.S     ADDREFERENCE_ERR
        BSR.W     RESMGR_CONT_12
        BMI.S     ADDREFERENCE_ERR
        CMP.W     ($0A58).W,D6
        BNE.S     ADDREFERENCE_ERR
        BSR.W     RESMGR_CONT_16
        MOVE.L    A0,-(SP)
        MOVE.W    (A2),-(SP)
        BSR.W     RETURNS_21
        SUBA.L    A1,A1
        BSR.W     CHECKLOAD_OK_4_CONT
        BEQ.S     ADDRESOURCE_EMPTY_CONT_3
        ADDQ.W    #6,SP
        BRA.W     ADDREFERENCE_ERR
ADDRESOURCE_EMPTY_CONT_3:
        BSR.W     ADDRESOURCE_CONT
        MOVEA.L   8(A6),A0
        BSR.W     RMVERESOURCE_EMPTY
        MOVE.W    $C(A6),(A2)
        CLR.L     4(A2)
        BSET.B    #7,4(A2)
        ADDQ.W    #8,A2
        MOVE.W    (SP)+,(A2)
        MOVEA.L   (SP)+,A0
        BSR.W     RMVERESOURCE_EMPTY
ADDREFERENCE_ERR:
        BRA.W     SETRESINFO_ERR
RmveResource:
        BSR.W     RESMGR_PROLOG
        MOVE.W    #$FF3C,($0A60).W
        MOVEA.L   (A0),A1
        BSR.W     RESMGR_CONT_12
        BMI.S     RMVERESOURCE_EXIT
        BTST.B    #3,4(A2)
        BNE.S     RMVERESOURCE_EXIT
        CMP.W     ($0A5A).W,D6
        BNE.S     RMVERESOURCE_EXIT
        BCLR.B    #5,(A1)
        MOVEQ     #96,D0
RMVERESOURCE_MARK:
        MOVEA.L   (A4),A0
        OR.B      D0,$16(A0)
        BSR.W     RMVERESOURCE_CONT_4_CONT
        MOVEQ     #-12,D7
        MOVEA.L   A2,A0
        SUBA.W    D7,A0
        BSR.W     RETURNS_26
        MOVEA.L   (A4),A1
        ADDA.W    $1A(A1),A1
        MOVE.L    D7,D0
        BSR.W     RMVERESOURCE_CONT_4
        MOVEA.L   A2,A0
        ADDQ.W    #8,A0
        SUBQ.W    #1,D5
        BMI.S     RMVERESOURCE_TYPE_DEC
        BSR.W     ADDRESOURCE_LOOP
RMVERESOURCE_TYPE_DEC:
        SUBQ.W    #1,4(A2)
        BPL.S     RMVERESOURCE_KEEP_TYPE
        ADDQ.W    #8,A2
        MOVEA.L   A2,A0
        ADDA.W    D0,A1
        MOVEQ     #-8,D0
        ADD.L     D0,D7
        BSR.W     RMVERESOURCE_CONT_4
        MOVEA.L   (A4),A0
        ADDA.W    $18(A0),A0
        SUBQ.W    #1,(A0)
        MOVE.W    (A0)+,D5
        BMI.S     RMVERESOURCE_KEEP_TYPE
        BSR.W     ADDRESOURCE_LOOP
RMVERESOURCE_KEEP_TYPE:
        MOVE.L    D7,D0
        BSR.W     RMVERESOURCE_CONT
        CLR.W     ($0A60).W
RMVERESOURCE_EXIT:
        BRA.W     RESMGR_EXIT_5
RmveReference:
        BSR.W     RESMGR_PROLOG
        MOVE.W    #$FF3B,($0A60).W
        MOVEA.L   (A0),A1
        BSR.W     RETURNS_24_CONT_4
        BMI.S     RMVERESOURCE_EXIT
        BTST.B    #3,4(A2)
        BNE.S     RMVERESOURCE_EXIT
        ADDQ.W    #8,A2
        BSR.W     RMVERESOURCE_CONT_4_CONT
        SUBQ.W    #8,A2
        MOVEQ     #32,D0
        BRA.W     RMVERESOURCE_MARK
ResError:
        MOVE.W    ($0A60).W,4(SP)
        RTS
RMVERESOURCE_EMPTY:
        MOVEM.L   D0-D2/A0-A1,-(SP)
        MOVEQ     #-1,D2
        TST.B     (A0)
        BEQ.S     RMVERESOURCE_OK
        MOVEA.L   (A4),A1
        MOVE.L    $C(A1),D1
        MOVE.L    D1,D2
        MOVEQ     #0,D0
        MOVE.B    (A0),D0
        ADDQ.L    #1,D0
        BSR.W     RMVERESOURCE_CONT_OK
        MOVEA.L   (A4),A1
        MOVE.W    $1A(A1),D0
        SUB.W     D0,D2
        ADDA.L    D1,A1
        BSR.W     GETRESINFO_CONT
RMVERESOURCE_OK:
        MOVE.W    D2,2(A2)
        MOVEM.L   (SP)+,D0-D2/A0-A1
        RTS
RMVERESOURCE_CONT:
        MOVEM.L   D0-D1/A0-A1,-(SP)
        MOVEA.L   (A4),A0
        MOVE.L    $C(A0),D1
        TST.L     D0
        BMI.S     RMVERESOURCE_CONT_CONT
        BSR.S     RMVERESOURCE_CONT_OK
        MOVEA.L   (A4),A0
RMVERESOURCE_CONT_CONT:
        MOVEA.L   A0,A1
        ADDA.W    $1A(A0),A0
        ADD.W     D0,$1A(A1)
        ADDA.L    D1,A1
        BSR.S     RMVERESOURCE_CONT_4
        TST.L     D0
        BPL.S     RMVERESOURCE_CONT_CONT_2
        BSR.S     RMVERESOURCE_CONT_OK
RMVERESOURCE_CONT_CONT_2:
        MOVEM.L   (SP)+,D0-D1/A0-A1
        RTS
RMVERESOURCE_CONT_OK:
        SUBA.L    (A4),A3
        SUBA.L    (A4),A2
        MOVEM.L   D0/A0,-(SP)
        MOVEA.L   (A4),A0
        ADD.L     $C(A0),D0
        MOVE.L    D0,$C(A0)
        MOVEA.L   A4,A0
        _SetHandleSize
        BSR.W     CHECKLOAD_OK_3
        MOVEM.L   (SP)+,D0/A0
        ADDA.L    (A4),A3
        ADDA.L    (A4),A2
        RTS
RMVERESOURCE_CONT_4:
        MOVEM.L   D0/A0-A1,-(SP)
        EXG       D0,A1
        SUB.L     A0,D0
        AND.L     Lo3Bytes,D0
        ADDA.L    A0,A1
        _BlockMove
        MOVEM.L   (SP)+,D0/A0-A1
        RTS
RMVERESOURCE_CONT_4_CONT:
        MOVEM.L   D0-D2/A0-A1,-(SP)
        MOVE.W    2(A2),D2
        BMI.S     RMVERESOURCE_CONT_4_CONT_4
        MOVEA.L   (A4),A0
        MOVEA.L   A0,A1
        ADDA.W    $1A(A0),A0
        ADDA.W    D2,A0
        ADDA.L    $C(A1),A1
        MOVEQ     #0,D0
        MOVE.B    (A0),D0
        ADDQ.L    #1,D0
        ADDA.L    D0,A0
        NEG.L     D0
        MOVE.L    D0,D1
        BSR.S     RMVERESOURCE_CONT_4
        BSR.S     RMVERESOURCE_CONT_OK
        MOVEM.L   D3-D7/A2-A4,-(SP)
        BSR.W     RETURNS_24
RMVERESOURCE_CONT_4_CONT_2:
        LEA       2(A2),A1
        MOVE.B    4(A2),D0
RMVERESOURCE_CONT_4_NO:
        TST.W     (A1)
        BMI.S     RMVERESOURCE_CONT_4_CONT_3
        CMP.W     (A1),D2
        BGE.S     RMVERESOURCE_CONT_4_CONT_3
        ADD.W     D1,(A1)
RMVERESOURCE_CONT_4_CONT_3:
        ADDQ.W    #8,A1
        BCLR.B    #7,D0
        BNE.S     RMVERESOURCE_CONT_4_NO
        BSR.W     RETURNS_28
        BPL.S     RMVERESOURCE_CONT_4_CONT_2
        MOVEM.L   (SP)+,D3-D7/A2-A4
RMVERESOURCE_CONT_4_CONT_4:
        MOVEM.L   (SP)+,D0-D2/A0-A1
        MOVE.W    MinusOne,2(A2)
        RTS
