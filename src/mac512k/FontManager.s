; FontManager.s
; Font Manager
; $00B280-$00B690

InitFonts:
        MOVE.L    D3,-(SP)
        MOVEQ     #-1,D0
        MOVE.W    D0,($0988).W
        BSR.W     FM_INSTALL_DEFAULTS
        CLR.W     ($098E).W
        CLR.B     ($0A63).W
        MOVE.W    SPFont,($0984).W
        MOVEQ     #12,D3
        MOVE.W    D3,($0986).W
        BSR.W     SWAPFONT_CONT_27
        MOVE.L    A0,($0980).W
        MOVE.L    (SP)+,D3
        LEA       SwapFont(PC),A0
        MOVE.L    A0,($08E0).W
        RTS
SWAPFONT_RETRY:
        TST.B     5(A3)
        BEQ.S     SWAPFONT_CONT
SWAPFONT_OK:
        BRA.W     FM_SWAPFONT_MID
SwapFont:
        LEA       ($0998).W,A0
        MOVE.L    A0,8(SP)
        MOVE.L    A3,-(SP)
        MOVEA.L   8(SP),A3
        CLR.W     ($0998).W
        MOVEA.L   A3,A0
        LEA       ($0988).W,A1
        CMPM.L    (A0)+,(A1)+
        BNE.S     SWAPFONT_OK
        MOVE.B    (A0)+,D0
        MOVE.B    (A1)+,D1
        CMPM.B    (A0)+,(A1)+
        BNE.S     SWAPFONT_RETRY
SWAPFONT_CONT:
        CMPM.W    (A0)+,(A1)+
        BNE.S     SWAPFONT_OK
        CMPM.L    (A0)+,(A1)+
        BNE.S     SWAPFONT_OK
        CMPM.L    (A0)+,(A1)+
        BNE.S     SWAPFONT_OK
        CMP.B     D1,D0
        BNE.S     FM_SAVEREGS_TAIL
FM_LOADFONTRES:
        MOVEA.L   ($099A).W,A0
        TST.L     (A0)
        BNE.S     FM_EPILOGUE
        MOVE.L    A0,-(SP)
        _LoadResource
        TST.W     ($0A60).W
        BEQ.S     FM_EPILOGUE
        MOVE.L    ($0980).W,($099A).W
FM_EPILOGUE:
        MOVEA.L   (SP)+,A3
        MOVE.L    (SP)+,(SP)
        RTS
FM_SAVEREGS_TAIL:
        MOVEM.L   D3-D7,-(SP)
FM_APPLY_STYLE:
        LEA       ($099E).W,A0
        CLR.L     (A0)+
        CLR.W     (A0)+
        CLR.B     (A0)+
        MOVE.B    4(A3),D1
        BEQ.S     FM_SWAPFONT_NOCTL
        MOVEQ     #0,D2
        LEA       ($09B6).W,A1
        MOVEQ     #6,D0
        LEA       ($099E).W,A0
SWAPFONT_LOOP:
        MOVE.B    (A1)+,D2
        MOVE.B    (A1)+,D3
        MOVE.B    (A1)+,D4
        LSR.W     #1,D1
        BCC.S     SWAPFONT_SKIP
        ADD.B     D3,0(A0,D2.W)
        ADD.B     D4,($09A4).W
SWAPFONT_SKIP:
        DBF       D0,SWAPFONT_LOOP
        BTST.B    #2,4(A3)
        BEQ.S     FM_SWAPFONT_NOCTL
        LEA       ($09A0).W,A0
        MOVE.B    (A1)+,(A0)+
        MOVE.B    (A1)+,(A0)+
        MOVE.B    (A1)+,(A0)+
FM_SWAPFONT_NOCTL:
        MOVEQ     #-1,D0
        MOVE.B    6(A3),D0
        BEQ.S     FM_COPY_INPUT
        MOVEQ     #50,D1
        SUBA.L    D1,SP
        MOVEA.L   SP,A0
        MOVE.W    D0,$18(A0)
        MOVE.W    #8,$1A(A0)
        MOVE.L    A3,$1C(A0)
        MOVE.W    6(A3),$20(A0)
        _Control
        ADDA.L    D1,SP
FM_COPY_INPUT:
        MOVEA.L   A3,A0
        LEA       ($0988).W,A1
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.B    ($0986).W,($098D).W
        MOVEM.L   (SP)+,D3-D7
        BRA.W     FM_LOADFONTRES
FM_SWAPFONT_MID:
        MOVEM.L   D3-D7,-(SP)
        MOVE.W    6(A3),D0
        CMP.W     ($098E).W,D0
        BEQ.S     FM_LOAD_METRICS
        BSR.W     SWAPFONT_CONT_39
FM_LOAD_METRICS:
        BSR.S     SWAPFONT_CONT_27_CONT_3
        MOVEA.L   ($099A).W,A0
        MOVE.L    A0,-(SP)
        _LoadResource
        MOVEA.L   (A0),A0
        LEA       ($09A5).W,A1
        MOVE.B    $13(A0),(A1)+
        MOVE.B    $15(A0),(A1)+
        MOVE.B    7(A0),(A1)+
        MOVE.B    $17(A0),(A1)
        BRA.W     FM_APPLY_STYLE
FM_GET_SIZE:
        MOVE.W    2(A3),D5
        BNE.S     FM_GET_SIZE_RTS
        MOVE.B    ($0987).W,D5
FM_GET_SIZE_RTS:
        RTS
FM_FINDFONT:
        TST.B     5(A3)
        BNE.S     SWAPFONT_CONT_27
        SUBQ.W    #4,SP
        CLR.B     ($0986).W
        MOVE.L    #$46574944,-(SP)
        MOVE.W    D3,-(SP)
        _GetResource
        MOVE.L    (SP)+,D0
        BNE.S     SWAPFONT_CONT_27_CONT
SWAPFONT_CONT_27:
        SUBQ.W    #4,SP
        MOVE.L    #$464F4E54,-(SP)
        MOVE.W    D3,-(SP)
        _GetResource
        ST.B      ($0986).W
        MOVE.L    (SP)+,D0
SWAPFONT_CONT_27_CONT:
        MOVEA.L   D0,A0
        RTS
SWAPFONT_CONT_27_CONT_2:
        ANDI.W    #$FF80,D3
        OR.W      D0,D3
        RTS
SWAPFONT_CONT_27_CONT_3:
        BSR.S     FM_GET_SIZE
        MOVE.W    (A3),D3
        CMPI.W    #1,D3
        BNE.S     SWAPFONT_CONT_27_NO
SWAPFONT_CONT_27_CONT_4:
        MOVE.W    ($0984).W,D3
SWAPFONT_CONT_27_NO:
        SUBA.W    #$000E,SP
        MOVE.W    ($09B4).W,-(SP)
        MOVE.W    #$0050,-(SP)
        _FixRatio
        SUBQ.W    #4,SP
        MOVE.W    $A(A3),-(SP)
        MOVE.W    $E(A3),-(SP)
        _FixRatio
        _FixMul
        CLR.W     -(SP)
        MOVE.W    2(A3),-(SP)
        BNE.S     SWAPFONT_CONT_27_NO_2
        MOVE.B    ($0987).W,1(SP)
SWAPFONT_CONT_27_NO_2:
        _FixMul
        _FixRound
        MOVE.W    (SP)+,D0
        ANDI.W    #$007F,D0
        ASL.W     #7,D3
        OR.W      D0,D3
        MOVE.W    D0,D7
        BSR.W     FM_FINDFONT
        BNE.S     SWAPFONT_CONT_27_CONT_8
        MOVE.W    D3,D4
        MOVE.W    D7,D0
        CMPI.W    #$0040,D0
        BGE.S     SWAPFONT_CONT_27_CONT_5
        ADD.W     D0,D0
        BSR.S     SWAPFONT_CONT_27_CONT_2
        BSR.W     FM_FINDFONT
        BNE.S     SWAPFONT_CONT_27_CONT_8
SWAPFONT_CONT_27_CONT_5:
        MOVE.W    D7,D0
        LSR.W     #1,D0
        BCS.S     SWAPFONT_CONT_27_CONT_6
        BSR.S     SWAPFONT_CONT_27_CONT_2
        BSR.W     FM_FINDFONT
        BNE.S     SWAPFONT_CONT_27_CONT_8
SWAPFONT_CONT_27_CONT_6:
        MOVE.W    D4,D3
        MOVEQ     #1,D6
SWAPFONT_CONT_27_CONT_7:
        ADD.W     D6,D3
        ANDI.W    #$007F,D3
        BEQ.S     SWAPFONT_CONT_27_CONT_11
        MOVE.W    D4,D0
        ANDI.W    #$FF80,D0
        OR.W      D0,D3
        BSR.W     FM_FINDFONT
        BEQ.S     SWAPFONT_CONT_27_CONT_7
SWAPFONT_CONT_27_CONT_8:
        MOVE.L    A0,($099A).W
        BSR.W     FM_GET_SIZE
        SUBQ.W    #4,SP
        MOVE.W    D5,-(SP)
        MOVE.W    D3,-(SP)
        ANDI.W    #$007F,(SP)
        _FixRatio
        MOVE.L    (SP)+,D6
        MOVEQ     #0,D5
        BSR.S     SWAPFONT_CONT_27_CONT_9
        MOVEQ     #2,D5
SWAPFONT_CONT_27_CONT_9:
        SUBA.W    #$000C,SP
        MOVE.W    8(A3,D5.W),-(SP)
        MOVE.W    $C(A3,D5.W),-(SP)
        _FixRatio
        SUBQ.W    #4,SP
        LEA       ($09B2).W,A0
        MOVE.W    0(A0,D5.W),-(SP)
        MOVE.W    #$0050,-(SP)
        _FixRatio
        _FixMul
        MOVE.L    D6,-(SP)
        _FixMul
        LEA       ($09AA).W,A0
        MOVE.L    (SP)+,D0
        LSR.L     #$8,D0
        ADDQ.W    #8,D0
        ANDI.W    #$FFF0,D0
        MOVE.W    D0,0(A0,D5.W)
        MOVE.W    #$0100,4(A0,D5.W)
        TST.B     ($0A63).W
        BEQ.S     SWAPFONT_CONT_27_CONT_10
        MOVE.W    #$0100,0(A0,D5.W)
SWAPFONT_CONT_27_CONT_10:
        RTS
SWAPFONT_CONT_27_CONT_11:
        NEG.W     D6
        BPL.W     SWAPFONT_CONT_27_CONT_4
        MOVE.W    D4,D3
        BRA.W     SWAPFONT_CONT_27_CONT_7
SWAPFONT_CONT_39:
        TST.W     D0
        BEQ.S     FM_INSTALL_DEFAULTS
        MOVEQ     #-1,D0
        MOVE.B    6(A3),D0
        MOVEQ     #50,D1
        SUBA.L    D1,SP
        LEA       $18(SP),A0
        MOVE.W    D0,(A0)+
        MOVE.W    #8,(A0)+
        LEA       ($09B2).W,A1
        MOVE.L    A1,(A0)+
        MOVE.W    6(A3),(A0)+
        MOVEA.L   SP,A0
        _Status
        ADDA.L    D1,SP
        RTS
FM_INSTALL_DEFAULTS:
        LEA       ($09B2).W,A1
        LEA       FM_DEFAULTS_DATA(PC),A0
        MOVEQ     #28,D0
        _BlockMove
        RTS
FM_DEFAULTS_DATA:
        DC.W      $0050,$0050,$0001,$0101,$0801,$0000,$0005,$0101
        DC.W      $0502,$0200,$00FF,$0000,$0101,$0101,$0077,$7A3B
        DC.W      $C935,$3019,$80AF,$3018,$7A60,$1809,$0060,$3198
        DC.W      $0972,$7BBA,$49BF,$E09D,$0102,$20BF,$4088,$01F1
        DC.W      $FE02,$0A81,$BC04,$0703,$9A08,$040F
FM_DEFAULTS_DATA_CONT:
        DC.W      $8099,$1FC0,$3760,$B90F,$0403,$DF0F,$9808,$3760
        DC.W      $1FC1,$A804
FM_DEFAULTS_DATA_CONT_2:
        DC.W      $0F80,$0202,$9A01,$0487,$0800
GetFName:
        MOVE.L    D3,-(SP)
        CLR.W     ($0A5E).W
        MOVE.W    $C(SP),D3
        CMPI.W    #1,D3
        BNE.S     GETFNAME_CONT_2
        MOVE.W    ($0984).W,D3
GETFNAME_CONT_2:
        ASL.W     #7,D3
        BSR.W     SWAPFONT_CONT_27
        BEQ.S     GETFNAME_FOUND_2
        MOVE.L    A0,-(SP)
        PEA       Scratch8
        MOVE.L    (SP),-(SP)
        MOVE.L    $14(SP),-(SP)
        _GetResInfo
GETFNAME_EXIT:
        ST.B      ($0A5E).W
        MOVE.L    (SP)+,D3
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP
        JMP       (A0)
GETFNAME_FOUND_2:
        MOVEA.L   8(SP),A0
        CLR.W     (A0)
        BRA.S     GETFNAME_EXIT
GetFNum:
        LINK.W    A6,#-$10E
        CLR.W     ($0A5E).W
        SUBQ.W    #4,SP
        MOVE.L    #$464F4E54,-(SP)
        MOVE.L    $C(A6),-(SP)
        _GetNamedResource
        MOVE.L    (SP)+,D0
        BEQ.S     SWAPFONT_CONT_45_CONT_4
        MOVE.L    D0,-(SP)
        PEA       -4(A6)
        PEA       -8(A6)
        PEA       -$10E(A6)
        _GetResInfo
        MOVEA.L   8(A6),A0
        MOVE.W    -4(A6),D0
        LSR.W     #7,D0
        MOVE.W    D0,(A0)
SWAPFONT_CONT_45_CONT_3:
        ST.B      ($0A5E).W
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        JMP       (A0)
SWAPFONT_CONT_45_CONT_4:
        MOVEA.L   8(A6),A0
        CLR.W     (A0)
        BRA.S     SWAPFONT_CONT_45_CONT_3
SetFontLock:
        MOVEA.L   ($099A).W,A1
        MOVE.L    A1,-(SP)
        TST.B     8(SP)
        BNE.S     SWAPFONT_CONT_45_NO
        BSET.B    #6,(A1)
        _ReleaseResource
SWAPFONT_CONT_45_CONT_5:
        MOVEA.L   (SP)+,A0
        ADDQ.W    #2,SP
        JMP       (A0)
SWAPFONT_CONT_45_NO:
        _LoadResource
        BCLR.B    #6,(A1)
        BRA.S     SWAPFONT_CONT_45_CONT_5
RealFont:
        CLR.W     8(SP)
        CLR.W     ($0A5E).W
        MOVE.W    6(SP),D0
        ASL.W     #7,D0
        MOVE.W    4(SP),D1
        ANDI.W    #$007F,D1
        BEQ.S     SWAPFONT_CONT_45_CONT_6
        OR.W      D1,D0
        SUBQ.W    #4,SP
        MOVE.L    #$464F4E54,-(SP)
        MOVE.W    D0,-(SP)
        _GetResource
        TST.L     (SP)+
        BEQ.S     SWAPFONT_CONT_45_CONT_6
        ADDQ.B    #1,8(SP)
SWAPFONT_CONT_45_CONT_6:
        ST.B      ($0A5E).W
        MOVE.L    (SP)+,(SP)
        RTS
