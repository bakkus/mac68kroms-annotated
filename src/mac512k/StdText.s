; StdText.s
; QuickDraw text state: font, face, mode, size
; $005C06-$0060AC

StdText:
        LINK.W    A6,#-4
        MOVEM.L   D5-D7/A3-A4,-(SP)
        MOVE.W    $14(A6),D6
        BLE.W     STDTEXT_NOTPIC_RESTORE
        JSR       CheckPic(PC)
        BLE.W     STDTEXT_NOTPIC
        MOVEA.L   $5C(A3),A4
        MOVEA.L   (A4),A4
        MOVE.W    $44(A3),D7
        CMP.W     $12(A4),D7
        BEQ.S     FONTOK
        MOVE.B    #3,-(SP)
        JSR       PutPicByte(PC)
        MOVE.W    D7,-(SP)
        JSR       PutPicWord(PC)
        MOVEA.L   $5C(A3),A4
        MOVEA.L   (A4),A4
        MOVE.W    D7,$12(A4)
FONTOK:
        MOVE.B    $46(A3),D7
        CMP.B     $14(A4),D7
        BEQ.S     FACEOK
        MOVE.B    #4,-(SP)
        JSR       PutPicByte(PC)
        MOVE.B    D7,-(SP)
        JSR       PutPicByte(PC)
        MOVEA.L   $5C(A3),A4
        MOVEA.L   (A4),A4
        MOVE.B    D7,$14(A4)
FACEOK:
        MOVE.W    $48(A3),D7
        CMP.W     $16(A4),D7
        BEQ.S     STDTEXT_MODEOK
        MOVE.B    #5,-(SP)
        JSR       PutPicByte(PC)
        MOVE.W    D7,-(SP)
        JSR       PutPicWord(PC)
        MOVEA.L   $5C(A3),A4
        MOVEA.L   (A4),A4
        MOVE.W    D7,$16(A4)
STDTEXT_MODEOK:
        MOVE.W    $4A(A3),D7
        CMP.W     $18(A4),D7
        BEQ.S     STDTEXT_SIZEOK
        MOVE.B    #$0D,-(SP)
        JSR       PutPicByte(PC)
        MOVE.W    D7,-(SP)
        JSR       PutPicWord(PC)
        MOVEA.L   $5C(A3),A4
        MOVEA.L   (A4),A4
        MOVE.W    D7,$18(A4)
STDTEXT_SIZEOK:
        MOVE.L    $4C(A3),D7
        CMP.L     $1A(A4),D7
        BEQ.S     SPOK
        MOVE.B    #6,-(SP)
        JSR       PutPicByte(PC)
        MOVE.L    D7,-(SP)
        JSR       PutPicLong(PC)
        MOVEA.L   $5C(A3),A4
        MOVEA.L   (A4),A4
        MOVE.L    D7,$1A(A4)
SPOK:
        MOVE.L    $C(A6),D7
        MOVE.L    8(A6),D5
        CMP.L     $1E(A4),D7
        BNE.S     STDTEXT_NOTSAME
        CMP.L     $22(A4),D5
        BEQ.S     STDTEXT_NOTSAME_NO
STDTEXT_NOTSAME:
        MOVE.B    #$10,-(SP)
        JSR       PutPicByte(PC)
        MOVE.L    D7,-(SP)
        JSR       PutPicLong(PC)
        MOVE.L    D5,-(SP)
        JSR       PutPicLong(PC)
        MOVEA.L   $5C(A3),A4
        MOVEA.L   (A4),A4
        MOVE.L    D7,$1E(A4)
        MOVE.L    D5,$22(A4)
STDTEXT_NOTSAME_NO:
        MOVE.L    $30(A3),D5
        SUB.L     $26(A4),D5
        MOVE.L    D5,D0
        ANDI.L    #$FF00FF00,D0
        BEQ.S     SHORT
        MOVE.B    #$28,-(SP)
        JSR       PutPicByte(PC)
        MOVE.L    $30(A3),-(SP)
        JSR       PutPicLong(PC)
        BRA.S     TEXT2
SHORT:
        MOVE.L    D5,D0
        ANDI.L    #$FF0000,D0
        BNE.S     DV
        MOVE.B    #$29,-(SP)
        JSR       PutPicByte(PC)
        BRA.S     STDTEXT_SHARE2
DV:
        TST.B     D5
        BNE.S     STDTEXT_DHDV
        MOVE.B    #$2A,-(SP)
        JSR       PutPicByte(PC)
        BRA.S     SHARE1
STDTEXT_DHDV:
        MOVE.B    #$2B,-(SP)
        JSR       PutPicByte(PC)
        MOVE.B    D5,-(SP)
        JSR       PutPicByte(PC)
SHARE1:
        SWAP      D5
STDTEXT_SHARE2:
        MOVE.B    D5,-(SP)
        JSR       PutPicByte(PC)
TEXT2:
        MOVE.B    D6,-(SP)
        JSR       PutPicByte(PC)
        MOVE.L    $10(A6),-(SP)
        MOVE.W    D6,-(SP)
        JSR       PutPicData(PC)
        MOVEA.L   $5C(A3),A4
        MOVEA.L   (A4),A4
        MOVE.L    $30(A3),$26(A4)
STDTEXT_NOTPIC:
        MOVE.W    D6,-(SP)
        MOVE.L    $10(A6),-(SP)
        MOVE.L    $C(A6),-(SP)
        MOVE.L    8(A6),-(SP)
        JSR       DrText(PC)
STDTEXT_NOTPIC_RESTORE:
        MOVEM.L   (SP)+,D5-D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000E,SP
        JMP       (A0)
CallText:
        MOVEA.L   (SP)+,A0
        MOVE.L    #$10001,-(SP)
        MOVE.L    (SP),-(SP)
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.L    $68(A0),D0
        LEA       StdText(PC),A0
        BEQ.S     CALLTEXT_CONT
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0
CALLTEXT_CONT:
        JMP       (A0)
TextFont:
        MOVEQ     #68,D0
        JMP       L_mPortWord(PC)
TextFace:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.B    5(SP),$46(A0)
        MOVEA.L   (SP)+,A0
        ADDQ.W    #2,SP
        JMP       (A0)
TextMode:
        MOVEQ     #72,D0
        JMP       L_mPortWord(PC)
TextSize:
        MOVEQ     #74,D0
        JMP       L_mPortWord(PC)
SpaceExtra:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.L    4(SP),$4C(A0)
        MOVE.L    (SP)+,(SP)
        RTS
DrawChar:
        MOVE.W    #1,-(SP)
        PEA       7(SP)
        JSR       CallText(PC)
        MOVEA.L   (SP)+,A0
        ADDQ.W    #2,SP
        JMP       (A0)
DrawString:
        MOVEA.L   4(SP),A0
        CLR.W     D0
        MOVE.B    (A0)+,D0
        MOVE.W    D0,-(SP)
        MOVE.L    A0,-(SP)
        JSR       CallText(PC)
        MOVE.L    (SP)+,(SP)
        RTS
DrawText:
        MOVEA.L   8(SP),A0
        ADDA.W    6(SP),A0
        MOVE.W    4(SP),D0
        MOVE.W    D0,-(SP)
        MOVE.L    A0,-(SP)
        JSR       CallText(PC)
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        JMP       (A0)
CharWidth:
        CLR.W     -(SP)
        MOVE.L    SP,-(SP)
        MOVE.W    #7,-(SP)
        MOVE.W    #1,-(SP)
        JSR       TextWidth(PC)
        MOVE.W    (SP)+,6(SP)
        MOVEA.L   (SP)+,A0
        ADDQ.W    #2,SP
        JMP       (A0)
StringWidth:
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0
        CLR.W     D0
        MOVE.B    (A0)+,D0
        MOVE.L    A0,-(SP)
        CLR.W     -(SP)
        MOVE.W    D0,-(SP)
        MOVE.L    A1,-(SP)
        JMP       TextWidth(PC)
TextWidth:
        LINK.W    A6,#-$10
        CLR.W     $10(A6)
        CLR.W     -(SP)
        MOVE.W    8(A6),-(SP)
        BLE.S     TEXTWIDTH_CONT_2
        MOVEA.L   $C(A6),A0
        ADDA.W    $A(A6),A0
        MOVE.L    A0,-(SP)
        MOVE.L    #$10001,-$C(A6)
        MOVE.L    #$10001,-$10(A6)
        PEA       -$C(A6)
        PEA       -$10(A6)
        PEA       -8(A6)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.L    $68(A0),D0
        BNE.S     TEXTWIDTH_NO
        JSR       StdTxMeas(PC)
        BRA.S     TEXTWIDTH_CONT
TEXTWIDTH_NO:
        MOVEA.L   D0,A0
        MOVEA.L   $28(A0),A0
        JSR       (A0)
TEXTWIDTH_CONT:
        MOVE.W    (SP)+,D1
        MULU.W    -$A(A6),D1
        DIVU.W    -$E(A6),D1
        MOVE.W    D1,$10(A6)
TEXTWIDTH_CONT_2:
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        JMP       (A0)
StdTxMeas:
        LINK.W    A6,#-$14
        MOVEM.L   D3-D7/A2-A4,-(SP)
        CLR.W     $1A(A6)
        MOVEA.L   (A5),A4
        MOVEA.L   (A4),A3
        MOVE.L    $4C(A3),-$AC(A4)
        LEA       -$10(A6),A1
        MOVE.W    $44(A3),(A1)+
        MOVE.W    $4A(A3),(A1)+
        MOVE.B    $46(A3),(A1)+
        TST.W     $42(A3)
        SPL.B     (A1)+
        MOVE.W    (A3),(A1)+
        MOVEA.L   $10(A6),A0
        MOVE.L    (A0),(A1)+
        MOVEA.L   $C(A6),A0
        MOVE.L    (A0),(A1)+
        CLR.L     -(SP)
        PEA       -$10(A6)
        JSR       SWAP_FONT_TRAMP(PC)
        MOVE.L    (SP),-$B0(A4)
        MOVEA.L   (SP)+,A4
        MOVEA.L   8(A6),A0
        CLR.L     (A0)
        CLR.L     4(A0)
        TST.L     2(A4)
        BEQ.W     TEXTWIDTH_RETURN
        MOVE.B    $D(A4),1(A0)
        MOVE.B    $E(A4),3(A0)
        MOVE.B    $F(A4),5(A0)
        MOVE.B    $10(A4),D0
        EXT.W     D0
        MOVE.W    D0,6(A0)
        MOVEA.L   $10(A6),A0
        MOVE.L    $12(A4),(A0)
        MOVEA.L   $C(A6),A0
        MOVE.L    $16(A4),(A0)
        MOVE.L    $4C(A3),D5
        BEQ.S     TEXTWIDTH_BODY
        CLR.L     -(SP)
        CLR.L     -(SP)
        CLR.L     -(SP)
        MOVE.W    -6(A6),-(SP)
        MOVE.W    -2(A6),-(SP)
        JSR       FixRatio(PC)
        CLR.L     -(SP)
        MOVE.W    $18(A4),-(SP)
        MOVE.W    $14(A4),-(SP)
        JSR       FixRatio(PC)
        JSR       FixMul(PC)
        MOVE.L    D5,-(SP)
        JSR       FixMul(PC)
        MOVE.L    (SP)+,D5
        MOVEA.L   (A5),A0
        MOVE.L    D5,-$AC(A0)
TEXTWIDTH_BODY:
        MOVE.W    $18(A6),D2
        BLE.S     TEXTWIDTH_RETURN
        MOVEA.L   2(A4),A2
        MOVEA.L   (A2),A2
        MOVE.B    $C(A4),D1
        EXT.W     D1
        TST.L     D5
        BNE.S     TEXTWIDTH_PER_CHAR
        MOVE.W    (A2),D0
        ANDI.W    #$2000,D0
        BEQ.S     TEXTWIDTH_PER_CHAR
        ADD.W     6(A2),D1
        MULS.W    D2,D1
        BRA.W     TEXTWIDTH_DONE
TEXTWIDTH_PER_CHAR:
        CLR.L     -$14(A6)
        MOVEA.L   $14(A6),A0
        MULS.W    D2,D1
        MOVEA.L   A2,A1
        ADDA.W    $10(A2),A1
        ADDA.W    $10(A2),A1
        MOVE.W    2(A2),D3
        MOVE.W    4(A2),D4
        CLR.W     D0
        BRA.S     TEXTWIDTH_LOOP_TEST
TEXTWIDTH_LOOP:
        MOVE.B    (A0)+,D0
        CMPI.B    #$20,D0
        BNE.S     TEXTWIDTH_NOTSPACE
        ADD.L     D5,-$14(A6)
TEXTWIDTH_NOTSPACE:
        CMP.W     D4,D0
        BLE.S     TEXTWIDTH_LOOKUP
TEXTWIDTH_USEMISSING:
        MOVE.W    D4,D0
        ADDQ.W    #1,D0
TEXTWIDTH_LOOKUP:
        SUB.W     D3,D0
        BLT.S     TEXTWIDTH_USEMISSING
        ADD.W     D0,D0
        MOVE.W    $10(A1,D0.W),D0
        CMPI.W    #$FFFF,D0
        BEQ.S     TEXTWIDTH_USEMISSING
        ANDI.W    #$00FF,D0
        ADD.W     D0,D1
TEXTWIDTH_LOOP_TEST:
        DBF       D2,TEXTWIDTH_LOOP
        ADD.W     -$14(A6),D1
TEXTWIDTH_DONE:
        MOVE.W    D1,$1A(A6)
TEXTWIDTH_RETURN:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$0012,SP
        JMP       (A0)
SWAP_FONT_TRAMP:
        JMP       FMSwapFont(PC)
GetFontInfo:
        LINK.W    A6,#-8
        MOVE.L    #$10001,-4(A6)
        MOVE.L    #$10001,-8(A6)
        CLR.L     -(SP)
        CLR.L     -(SP)
        PEA       -4(A6)
        PEA       -8(A6)
        MOVE.L    8(A6),-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.L    $68(A0),D0
        LEA       StdTxMeas(PC),A0
        BEQ.S     GETFONTINFO_USESTD
        MOVEA.L   D0,A0
        MOVEA.L   $28(A0),A0
GETFONTINFO_USESTD:
        JSR       (A0)
        TST.W     (SP)+
        MOVEA.L   (A5),A0
        MOVEA.L   -$B0(A0),A0
        MOVEA.L   8(A6),A1
        MOVE.B    $C(A0),D0
        EXT.W     D0
        ADD.W     D0,4(A1)
        CLR.W     D0
        MOVE.B    $B(A0),D0
        BEQ.S     GETFONTINFO_USESTD_SKIP_3
        ADDQ.W    #1,(A1)
        ADD.W     D0,2(A1)
GETFONTINFO_USESTD_SKIP_3:
        MOVE.L    -4(A6),D0
        CMP.L     -8(A6),D0
        BEQ.S     GETFONTINFO_USESTD_CONT
        MOVE.W    (A1),D0
        MULU.W    -4(A6),D0
        DIVU.W    -8(A6),D0
        MOVE.W    D0,(A1)+
        MOVE.W    (A1),D0
        MULU.W    -4(A6),D0
        DIVU.W    -8(A6),D0
        MOVE.W    D0,(A1)+
        MOVE.W    (A1),D0
        MULU.W    -2(A6),D0
        DIVU.W    -6(A6),D0
        MOVE.W    D0,(A1)+
        MOVE.W    (A1),D0
        MULU.W    -4(A6),D0
        DIVU.W    -8(A6),D0
        MOVE.W    D0,(A1)+
GETFONTINFO_USESTD_CONT:
        UNLK      A6
        MOVE.L    (SP)+,(SP)
        RTS
