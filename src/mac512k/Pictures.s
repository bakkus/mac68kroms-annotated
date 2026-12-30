; Pictures.s
; Pictures
; $00A4DC-$00B208

StdComment:
        LINK.W    A6,#0
        MOVEM.L   D6-D7,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        TST.L     $5C(A0)
        BEQ.S     STDCOMMENT_CONT_2
        MOVE.W    $E(A6),D6
        MOVE.W    $C(A6),D7
        BGT.S     STDCOMMENT_CONT
        MOVE.B    #$A0,-(SP)
        JSR       PutPicByte(PC)
        MOVE.W    D6,-(SP)
        JSR       PutPicWord(PC)
        BRA.S     STDCOMMENT_CONT_2
STDCOMMENT_CONT:
        MOVE.B    #$A1,-(SP)
        JSR       PutPicByte(PC)
        MOVE.W    D6,-(SP)
        JSR       PutPicWord(PC)
        MOVE.W    D7,-(SP)
        JSR       PutPicWord(PC)
        MOVE.L    8(A6),-(SP)
        JSR       HLock_Inline(PC)
        MOVEA.L   8(A6),A0
        MOVE.L    (A0),-(SP)
        MOVE.W    D7,-(SP)
        JSR       PutPicData(PC)
        MOVE.L    8(A6),-(SP)
        JSR       HUNLOCK_POP_RTS(PC)
STDCOMMENT_CONT_2:
        MOVEM.L   (SP)+,D6-D7
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        JMP       (A0)
StdGetPic:
        MOVEA.L   (SP)+,A0
        MOVE.W    (SP)+,D1
        MOVEA.L   (SP)+,A1
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0
        MOVE.W    -$9E(A0),D0
        ADD.W     D1,-$9E(A0)
        MOVEA.L   -$9C(A0),A0
        MOVEA.L   (A0),A0
        ADDA.W    D0,A0
        BRA.S     STDGETPIC_CONT
STDGETPIC_LOOP:
        MOVE.B    (A0)+,(A1)+
STDGETPIC_CONT:
        DBF       D1,STDGETPIC_LOOP
        RTS
StdPutPic:
        LINK.W    A6,#0
        MOVEM.L   D6-D7/A3,-(SP)
        MOVEA.L   (A5),A1
        MOVEA.L   (A1),A1
        TST.L     $5C(A1)
        BEQ.S     STDPUTPIC_CONT_5
        MOVEA.L   $5C(A1),A1
        MOVEA.L   (A1),A1
        MOVEA.L   (A1),A3
        MOVEA.L   (A3),A0
        MOVE.W    8(A6),D6
        MOVE.W    (A0),D0
        BMI.S     STDPUTPIC_CONT_5
        ADD.W     D6,D0
        BPL.S     STDPUTPIC_CONT_2
STDPUTPIC_CONT:
        MOVE.W    #$FFFF,(A0)
        MOVE.L    A3,-(SP)
        MOVE.W    #$000A,-(SP)
        JSR       SetHSize(PC)
        BRA.S     STDPUTPIC_CONT_5
STDPUTPIC_CONT_2:
        CMP.W     4(A1),D0
        BLE.S     STDPUTPIC_CONT_3
        ADDI.W    #$0100,D0
        BMI.S     STDPUTPIC_CONT
        MOVE.W    D0,4(A1)
        MOVE.L    A3,-(SP)
        MOVE.W    D0,-(SP)
        JSR       SetHSize(PC)
        MOVEA.L   (A3),A0
STDPUTPIC_CONT_3:
        MOVE.W    (A0),D0
        ADD.W     D6,(A0)
        ADDA.W    D0,A0
        MOVEA.L   $A(A6),A1
        BRA.S     STDPUTPIC_CONT_4
STDPUTPIC_LOOP:
        MOVE.B    (A1)+,(A0)+
STDPUTPIC_CONT_4:
        DBF       D6,STDPUTPIC_LOOP
STDPUTPIC_CONT_5:
        MOVEM.L   (SP)+,D6-D7/A3
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP
        JMP       (A0)
PicComment:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.L    $68(A0),D0
        LEA       StdComment(PC),A0
        BEQ.S     PICCOMMENT_USESTD
        MOVEA.L   D0,A0
        MOVEA.L   $24(A0),A0
PICCOMMENT_USESTD:
        JMP       (A0)
OpenPicture:
        LINK.W    A6,#0
        MOVEM.L   A3-A4,-(SP)
        CLR.L     $C(A6)
        MOVEA.L   (A5),A4
        MOVEA.L   (A4),A3
        TST.L     $5C(A3)
        BNE.W     OPENPICTURE_DONE
        JSR       HidePen(PC)
        CLR.L     -(SP)
        MOVE.W    #$005C,-(SP)
        JSR       NewHandle_Inline(PC)
        MOVEA.L   (SP)+,A4
        MOVE.L    A4,$5C(A3)
        CLR.L     -(SP)
        JSR       NewRgn(PC)
        CLR.L     -(SP)
        MOVE.W    #$0100,-(SP)
        JSR       NewHandle_Inline(PC)
        MOVEA.L   (SP)+,A1
        MOVE.L    A1,$C(A6)
        MOVEA.L   (A4),A4
        MOVE.L    A1,(A4)+
        MOVEA.L   (A1),A1
        MOVE.W    #$000A,(A1)+
        MOVEA.L   8(A6),A0
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.W    #$0100,(A4)+
        MOVE.L    (SP)+,(A4)+
        CLR.L     (A4)+
        CLR.L     (A4)+
        CLR.L     (A4)+
        MOVE.W    #1,(A4)+
        CLR.W     (A4)+
        CLR.L     (A4)+
        MOVE.L    #$10001,D0
        MOVE.L    D0,(A4)+
        MOVE.L    D0,(A4)+
        CLR.L     (A4)+
        CLR.L     (A4)+
        MOVE.L    D0,(A4)+
        MOVE.W    #8,(A4)+
        MOVEQ     #-1,D0
        MOVE.L    D0,(A4)+
        MOVE.L    D0,(A4)+
        MOVE.L    D0,(A4)+
        MOVE.L    D0,(A4)+
        CLR.L     (A4)+
        CLR.L     (A4)+
        CLR.L     (A4)+
        MOVE.L    $10(A3),(A4)+
        MOVE.L    #$21,(A4)+
        MOVE.L    #$1E,(A4)+
        MOVE.W    #$1101,-(SP)
        JSR       PutPicWord(PC)
OPENPICTURE_DONE:
        MOVEM.L   (SP)+,A3-A4
        UNLK      A6
        MOVE.L    (SP)+,(SP)
        RTS
ClosePicture:
        MOVEM.L   D6-D7/A3-A4,-(SP)
        MOVEA.L   (A5),A4
        MOVEA.L   (A4),A3
        MOVE.L    $5C(A3),D7
        BEQ.S     CLOSEPICTURE_GOHOME
        MOVE.B    #$FF,-(SP)
        JSR       PutPicByte(PC)
        MOVEA.L   D7,A0
        MOVEA.L   (A0),A0
        MOVE.L    6(A0),D6
        MOVEA.L   (A0),A1
        MOVEA.L   (A1),A0
        MOVE.W    (A0),D0
        BMI.S     CLOSEPICTURE_OVERFLO
        MOVE.L    A1,-(SP)
        MOVE.W    D0,-(SP)
        JSR       SetHSize(PC)
CLOSEPICTURE_OVERFLO:
        MOVE.L    D6,-(SP)
        JSR       DisposRgn(PC)
        MOVE.L    D7,-(SP)
        JSR       KILLPICTURE_BODY(PC)
        CLR.L     $5C(A3)
        JSR       ShowPen(PC)
CLOSEPICTURE_GOHOME:
        MOVEM.L   (SP)+,D6-D7/A3-A4
        RTS
KillPicture:
        JMP       KILLPICTURE_BODY(PC)
DrawPicture:
        LINK.W    A6,#-$A0
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVEA.L   (A5),A4
        MOVEA.L   (A4),A3
        MOVEA.L   8(A6),A0
        MOVE.W    6(A0),D0
        SUB.W     2(A0),D0
        BLE.W     DRAWPICTURE_GOHOME
        MOVE.W    D0,-$E(A6)
        MOVE.W    4(A0),D0
        SUB.W     (A0),D0
        BLE.W     DRAWPICTURE_GOHOME
        MOVE.W    D0,-$10(A6)
        LEA       -$18(A6),A1
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVEA.L   $C(A6),A0
        MOVEA.L   (A0),A0
        LEA       2(A0),A0
        MOVE.W    6(A0),D0
        SUB.W     2(A0),D0
        BLE.W     DRAWPICTURE_GOHOME
        MOVE.W    D0,-$A(A6)
        MOVE.W    4(A0),D0
        SUB.W     (A0),D0
        BLE.W     DRAWPICTURE_GOHOME
        MOVE.W    D0,-$C(A6)
        LEA       -$20(A6),A1
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVEA.L   A3,A0
        LEA       -$A0(A6),A1
        MOVEQ     #53,D0
STDPUTPIC_LOOP_2:
        MOVE.W    (A0)+,(A1)+
        DBF       D0,STDPUTPIC_LOOP_2
        CLR.L     -$A8(A4)
        MOVE.L    $C(A6),-$9C(A4)
        MOVE.W    #$000A,-$9E(A4)
        LEA       -$34(A6),A0
        CLR.L     (A0)+
        CLR.L     (A0)+
        CLR.L     (A0)+
        CLR.L     (A0)+
        CLR.L     (A0)+
        MOVE.L    $1C(A3),-4(A6)
        CLR.L     -(SP)
        JSR       NewRgn(PC)
        MOVE.L    (SP)+,-8(A6)
        CLR.L     -(SP)
        JSR       NewRgn(PC)
        MOVE.L    (SP)+,$1C(A3)
        LEA       $20(A3),A0
        CLR.L     (A0)+
        CLR.L     (A0)+
        MOVEQ     #-1,D0
        MOVE.L    D0,(A0)+
        MOVE.L    D0,(A0)+
        CLR.L     (A0)+
        MOVE.L    #$10001,D1
        MOVE.L    D1,(A0)+
        MOVE.W    #8,(A0)+
        MOVE.L    D0,(A0)+
        MOVE.L    D0,(A0)+
        ADDQ.W    #2,A0
        CLR.L     (A0)+
        MOVE.W    #1,(A0)+
        CLR.W     (A0)+
        CLR.L     (A0)+
        MOVE.L    #$21,(A0)+
        MOVE.L    #$1E,(A0)+
MORE:
        CLR.B     -(SP)
        PEA       -$34(A6)
        JSR       PicItem(PC)
        MOVE.B    (SP)+,D0
        BNE.S     MORE
        MOVE.L    -8(A6),-(SP)
        JSR       DisposRgn(PC)
        MOVE.L    $1C(A3),-(SP)
        JSR       DisposRgn(PC)
        LEA       -$A0(A6),A0
        MOVEQ     #53,D0
MORE_LOOP:
        MOVE.W    (A0)+,(A3)+
        DBF       D0,MORE_LOOP
        CLR.L     -$A8(A4)
        CLR.L     -$9C(A4)
        CLR.W     -$9E(A4)
DRAWPICTURE_GOHOME:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        JMP       (A0)
PicItem:
        LINK.W    A6,#-$134
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVEA.L   (A5),A4
        MOVEA.L   (A4),A3
        BSR.W     GETUBYTE
        MOVE.W    D0,D7
        CMPI.B    #$FF,D7
        BNE.S     NOTEND
        CLR.B     $C(A6)
        BRA.W     KILL1_EXIT
NOTEND:
        MOVE.B    #1,$C(A6)
        CMPI.W    #$0020,D7
        BCS.W     NOTEND_OK
        MOVE.B    D7,D0
        ANDI.W    #$00F0,D0
        BTST.B    #3,D7
        SNE.B     -$28(A6)
        ANDI.W    #7,D7
        LSR.W     #3,D0
        MOVE.W    PICITEM_DISPATCH_TBL(PC,D0.W),D0
        JMP       PICITEM_DISPATCH_TBL(PC,D0.W)
PICITEM_DISPATCH_TBL:
        DC.W      $0622,$0622,$01B2,$02C4,$02E0,$0304,$0320,$0348
        DC.W      $037C,$03B0,$0484,$0622,$0622,$0622,$0622,$0622
        DC.W      $0622
NOTEND_OK:
        ANDI.W    #$001F,D7
        ADD.W     D7,D7
        MOVE.W    PICITEM_OP_TBL(PC,D7.W),D0
        JMP       PICITEM_OP_TBL(PC,D0.W)
PICITEM_OP_TBL:
        DC.W      $05F2,$0040,$009E,$00A4,$00AA,$00B4,$00C0,$00C6
        DC.W      $0116,$011E,$0126,$012E,$014E,$00BA,$0092,$0098
        DC.W      $00E6,$010E,$05F2,$05F2,$05F2,$05F2,$05F2,$05F2
        DC.W      $05F2,$05F2,$05F2,$05F2,$05F2,$05F2,$05F2,$05F2
        BSR.W     GETHNDL
        MOVEA.L   8(A6),A2
        MOVE.L    -4(A6),-(SP)
        MOVE.L    $2C(A2),-(SP)
XCLIP2:
        JSR       CopyRgn(PC)
        MOVEA.L   8(A6),A2
        MOVE.L    -4(A6),-(SP)
        PEA       $14(A2)
        PEA       $1C(A2)
        JSR       MapRgn(PC)
        MOVEA.L   8(A6),A2
        MOVE.L    -4(A6),-(SP)
        MOVE.L    $30(A2),-(SP)
        MOVE.L    $1C(A3),-(SP)
        JSR       SectRgn(PC)
        BRA.W     KILL1
GET8:
        MOVEQ     #8,D6
        BRA.W     GETDONE
GET4:
        MOVEQ     #4,D6
        BRA.W     GETDONE
GET2:
        MOVEQ     #2,D6
        BRA.W     GETDONE
        LEA       $50(A3),A3
        BRA.S     GET4
        LEA       $54(A3),A3
        BRA.S     GET4
        LEA       $20(A3),A3
        BRA.S     GET8
        LEA       $44(A3),A3
        BRA.S     GET2
        LEA       $46(A3),A3
        MOVEQ     #1,D6
        BRA.W     GETDONE
        LEA       $48(A3),A3
        BRA.S     GET2
        LEA       $4A(A3),A3
        BRA.S     GET2
        LEA       $4C(A3),A3
        BRA.S     GET4
        JSR       GETWORD_NO(PC)
        MOVE.L    D0,$34(A3)
        PEA       $34(A3)
        MOVEA.L   8(A6),A2
        PEA       $14(A2)
        PEA       $1C(A2)
        JSR       ScalePt(PC)
        BRA.W     KILL1_EXIT
        MOVEA.L   8(A6),A3
        JSR       GETWORD_NO(PC)
        MOVE.L    D0,$24(A3)
        JSR       GETWORD_NO(PC)
        MOVE.L    D0,$28(A3)
        PEA       $24(A3)
        PEA       $14(A3)
        PEA       $1C(A3)
        JSR       ScalePt(PC)
        BRA.W     KILL1_EXIT
        BSR.W     GETUBYTE
        BRA.W     KILL1_EXIT
        LEA       $38(A3),A3
        BRA.W     GET2
        LEA       $3A(A3),A3
        BRA.W     GET8
        LEA       $28(A3),A3
        BRA.W     GET8
        JSR       GETWORD_NO(PC)
        MOVEA.L   8(A6),A2
        MOVE.L    D0,$10(A2)
        PEA       $10(A2)
        PEA       $14(A2)
        PEA       $1C(A2)
        JSR       ScalePt(PC)
        BRA.W     KILL1_EXIT
        JSR       GETWORD_NO(PC)
        MOVEA.L   8(A6),A2
        ADD.W     D0,$14(A2)
        ADD.W     D0,$18(A2)
        ADD.W     D0,-$A8(A4)
        SWAP      D0
        ADD.W     D0,$16(A2)
        ADD.W     D0,$1A(A2)
        ADD.W     D0,-$A6(A4)
        MOVE.L    $2C(A2),-(SP)
        CLR.L     -(SP)
        JSR       NewRgn(PC)
        MOVE.L    (SP),-4(A6)
        BRA.W     XCLIP2
        TST.B     -$28(A6)
        BNE.W     TEXTOP
        MOVEA.L   8(A6),A2
        MOVE.L    8(A2),D0
        BTST.B    #0,D7
        BNE.S     LNFROM
        BSR.W     GETWORD_NO
LNFROM:
        MOVE.L    D0,$30(A3)
        MOVE.L    D0,-$2C(A6)
        MOVEA.L   8(A6),A2
        PEA       $30(A3)
        PEA       $14(A2)
        PEA       $1C(A2)
        JSR       MapPt(PC)
        BTST.B    #1,D7
        BNE.S     SHORTLN
        BSR.W     GETWORD_NO
        MOVE.L    D0,-$2C(A6)
        BRA.S     LNOK
SHORTLN:
        BSR.W     GETSBYTE
        ADD.W     D0,-$2A(A6)
        BSR.W     GETSBYTE
        ADD.W     D0,-$2C(A6)
LNOK:
        MOVEA.L   8(A6),A2
        MOVE.L    -$2C(A6),8(A2)
        PEA       -$2C(A6)
        PEA       $14(A2)
        PEA       $1C(A2)
        JSR       MapPt(PC)
        MOVE.L    -$2C(A6),-(SP)
        LEA       StdLine(PC),A0
        MOVE.L    $68(A3),D0
        BEQ.W     CALL0
        MOVEA.L   D0,A0
        MOVEA.L   4(A0),A0
        BRA.W     CALL0
TEXTOP:
        ANDI.W    #3,D7
        BEQ.S     LONGTXT
        BTST.B    #0,D7
        BEQ.S     PICITEM_DHOK
        BSR.W     GETUBYTE
        MOVEA.L   8(A6),A2
        ADD.W     D0,$E(A2)
PICITEM_DHOK:
        BTST.B    #1,D7
        BEQ.S     TEXTOP2
        BSR.W     GETUBYTE
        MOVEA.L   8(A6),A2
        ADD.W     D0,$C(A2)
        BRA.S     TEXTOP2
LONGTXT:
        BSR.W     GETWORD_NO
        MOVEA.L   8(A6),A2
        MOVE.L    D0,$C(A2)
TEXTOP2:
        BSR.W     GETUBYTE
        MOVE.W    D0,D6
        PEA       -$12C(A6)
        MOVE.W    D6,-(SP)
        JSR       GetPicData(PC)
        MOVEA.L   8(A6),A2
        MOVE.L    $C(A2),$30(A3)
        PEA       $30(A3)
        PEA       $14(A2)
        PEA       $1C(A2)
        JSR       MapPt(PC)
        MOVE.W    D6,-(SP)
        PEA       -$12C(A6)
        MOVEA.L   8(A6),A2
        MOVE.L    $24(A2),-(SP)
        MOVE.L    $28(A2),-(SP)
        LEA       StdText(PC),A0
        MOVE.L    $68(A3),D0
        BEQ.W     CALL0
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0
        BRA.W     CALL0
        MOVE.B    D7,-(SP)
        BSR.W     GETRECT
        LEA       StdRect(PC),A0
        MOVE.L    $68(A3),D0
        BEQ.W     CALL0
        MOVEA.L   D0,A0
        MOVEA.L   8(A0),A0
        BRA.W     CALL0
        MOVE.B    D7,-(SP)
        BSR.W     GETRECT
        MOVEA.L   8(A6),A2
        MOVE.L    $10(A2),-(SP)
        LEA       StdRRect(PC),A0
        MOVE.L    $68(A3),D0
        BEQ.W     CALL0
        MOVEA.L   D0,A0
        MOVEA.L   $C(A0),A0
        BRA.W     CALL0
        MOVE.B    D7,-(SP)
        BSR.W     GETRECT
        LEA       StdOval(PC),A0
        MOVE.L    $68(A3),D0
        BEQ.W     CALL0
        MOVEA.L   D0,A0
        MOVEA.L   $10(A0),A0
        BRA.W     CALL0
        MOVE.B    D7,-(SP)
        BSR.W     GETRECT
        BSR.W     GETWORD
        MOVE.W    D0,-(SP)
        BSR.W     GETWORD
        MOVE.W    D0,-(SP)
        LEA       StdArc(PC),A0
        MOVE.L    $68(A3),D0
        BEQ.W     CALL0
        MOVEA.L   D0,A0
        MOVEA.L   $14(A0),A0
        BRA.W     CALL0
        BSR.W     GETHNDL
        MOVE.L    -4(A6),-(SP)
        MOVEA.L   8(A6),A2
        PEA       $14(A2)
        PEA       $1C(A2)
        JSR       MapPoly(PC)
        MOVE.B    D7,-(SP)
        MOVE.L    -4(A6),-(SP)
        LEA       StdPoly(PC),A0
        MOVE.L    $68(A3),D0
        BEQ.W     CALL1
        MOVEA.L   D0,A0
        MOVEA.L   $18(A0),A0
        BRA.W     CALL1
        BSR.W     GETHNDL
        MOVE.L    -4(A6),-(SP)
        MOVEA.L   8(A6),A2
        PEA       $14(A2)
        PEA       $1C(A2)
        JSR       MapRgn(PC)
        MOVE.B    D7,-(SP)
        MOVE.L    -4(A6),-(SP)
        LEA       StdRgn(PC),A0
        MOVE.L    $68(A3),D0
        BEQ.W     CALL1
        MOVEA.L   D0,A0
        MOVEA.L   $1C(A0),A0
        BRA.W     CALL1
        PEA       -$22(A6)
        MOVE.W    #$001A,-(SP)
        JSR       GetPicData(PC)
        MOVEA.L   8(A6),A2
        PEA       -$10(A6)
        PEA       $14(A2)
        PEA       $1C(A2)
        JSR       MapRect(PC)
        PEA       -$26(A6)
        PEA       -$18(A6)
        PEA       -$10(A6)
        BSR.W     GETWORD
        MOVE.W    D0,-(SP)
        TST.W     D7
        BNE.S     USERGN
        CLR.L     -(SP)
        BRA.S     USERGN_CONT
USERGN:
        BSR.W     GETHNDL
        MOVE.L    -4(A6),-(SP)
        MOVE.L    -4(A6),-8(A6)
USERGN_CONT:
        MOVE.W    -$1C(A6),D6
        SUB.W     -$20(A6),D6
        MOVE.W    D6,D5
        MULU.W    -$22(A6),D5
        CLR.L     -(SP)
        MOVE.W    D5,-(SP)
        JSR       NewHandle_Inline(PC)
        MOVE.L    (SP),-4(A6)
        JSR       HLock_Inline(PC)
        MOVEA.L   -4(A6),A0
        TST.B     -$28(A6)
        BEQ.S     PICITEM_NOPACK
        MOVE.L    (A0),-$134(A6)
        BRA.S     PICITEM_START1
PICITEM_MORE1:
        BSR.W     GETUBYTE
        PEA       -$12C(A6)
        MOVE.L    (SP),-$130(A6)
        MOVE.W    D0,-(SP)
        JSR       GetPicData(PC)
        PEA       -$130(A6)
        PEA       -$134(A6)
        MOVE.W    -$22(A6),-(SP)
        JSR       UnpackBits(PC)
PICITEM_START1:
        DBF       D6,PICITEM_MORE1
        BRA.S     DOBITS
PICITEM_NOPACK:
        MOVE.L    (A0),-(SP)
        MOVE.W    D5,-(SP)
        JSR       GetPicData(PC)
DOBITS:
        MOVEA.L   -4(A6),A0
        MOVE.L    (A0),-$26(A6)
        LEA       StdBits(PC),A0
        MOVE.L    $68(A3),D0
        BEQ.W     BITSOK
        MOVEA.L   D0,A0
        MOVEA.L   $20(A0),A0
BITSOK:
        JSR       (A0)
        MOVE.L    -4(A6),-(SP)
        JSR       HUNLOCK_POP_RTS(PC)
        TST.W     D7
        BEQ.W     KILL1
        BRA.W     KILL2
        BSR.W     GETWORD
        MOVE.W    D0,-(SP)
        TST.B     D7
        BNE.S     LONGCOM
        CLR.W     -(SP)
        CLR.L     -(SP)
        LEA       StdComment(PC),A0
        MOVE.L    $68(A3),D0
        BEQ.W     CALL0
        MOVEA.L   D0,A0
        MOVEA.L   $24(A0),A0
        BRA.W     CALL0
LONGCOM:
        BSR.W     GETWORD
        MOVE.W    D0,-(SP)
        CLR.W     D4
        BSR.W     GETHND2
        MOVE.L    -4(A6),-(SP)
        LEA       StdComment(PC),A0
        MOVE.L    $68(A3),D0
        BEQ.W     CALL1
        MOVEA.L   D0,A0
        MOVEA.L   $24(A0),A0
        BRA.W     CALL1
        MOVEA.L   (A5),A0
        MOVEA.L   -$7A(A0),A1
        MOVE.W    -$76(A0),D0
        LEA       LAYOUT(PC),A0
        MOVEQ     #24,D1
LOOP1:
        MOVE.L    (A0)+,(A1)
        ADDA.W    D0,A1
        DBF       D1,LOOP1
LOOP2:
        BRA.S     LOOP2
LAYOUT:
        DC.W      $0000,$0000,$7EE9,$D200,$44A9,$1A00,$74A9,$9610
        DC.W      $14A9,$1230,$74EF,$D260,$0000,$0040
        DC.B      'wtCXEW'
        DC.W      $C7FC,$7755,$4FFE,$4654,$4FF8,$4574,$4FF0,$0000
        DC.W      $0FF0,$7774,$EFF8,$5554,$8FFE,$7774,$CFFE,$5444
        DC.W      $87BC,$5447,$E318,$0000,$0000,$7745,$D7FE
        DC.B      'EmUJEU'
        DC.W      $D56E,$4545,$154C,$7745,$1D7A,$0000,$0000
GETDONE:
        MOVE.L    A3,-(SP)
        MOVE.W    D6,-(SP)
        JSR       GetPicData(PC)
        BRA.W     KILL1_EXIT
GETUBYTE:
        CLR.B     -(SP)
        MOVE.L    SP,-(SP)
        MOVE.W    #1,-(SP)
        JSR       GetPicData(PC)
        CLR.W     D0
        MOVE.B    (SP)+,D0
        RTS
GETSBYTE:
        CLR.B     -(SP)
        MOVE.L    SP,-(SP)
        MOVE.W    #1,-(SP)
        JSR       GetPicData(PC)
        MOVE.B    (SP)+,D0
        EXT.W     D0
        RTS
GETWORD:
        CLR.W     -(SP)
        MOVE.L    SP,-(SP)
        MOVE.W    #2,-(SP)
        JSR       GetPicData(PC)
        MOVE.W    (SP)+,D0
        RTS
GETWORD_NO:
        CLR.L     -(SP)
        MOVE.L    SP,-(SP)
        MOVE.W    #4,-(SP)
        JSR       GetPicData(PC)
        MOVE.L    (SP)+,D0
        RTS
GETRECT:
        TST.B     -$28(A6)
        BNE.S     SAME1
        MOVEA.L   8(A6),A2
        PEA       (A2)
        MOVE.W    #8,-(SP)
        JSR       GetPicData(PC)
SAME1:
        MOVEA.L   8(A6),A2
        MOVE.L    (A2),-$10(A6)
        MOVE.L    4(A2),-$C(A6)
        PEA       -$10(A6)
        PEA       $14(A2)
        PEA       $1C(A2)
        JSR       MapRect(PC)
        MOVEA.L   (SP)+,A0
        PEA       -$10(A6)
        JMP       (A0)
GETHNDL:
        MOVEQ     #2,D4
        BSR.S     GETWORD
GETHND2:
        MOVE.W    D0,D5
        CLR.L     -(SP)
        MOVE.W    D5,-(SP)
        JSR       NewHandle_Inline(PC)
        MOVE.L    (SP),-4(A6)
        JSR       HLock_Inline(PC)
        MOVEA.L   -4(A6),A0
        MOVEA.L   (A0),A0
        MOVE.W    D5,(A0)
        SUB.W     D4,D5
        PEA       0(A0,D4.W)
        MOVE.W    D5,-(SP)
        JSR       GetPicData(PC)
        MOVE.L    -4(A6),-(SP)
        JSR       HUNLOCK_POP_RTS(PC)
        RTS
CALL0:
        JSR       (A0)
        BRA.S     KILL1_EXIT
CALL1:
        JSR       (A0)
        BRA.S     KILL1
KILL2:
        MOVE.L    -8(A6),-(SP)
        JSR       KILLPICTURE_BODY(PC)
KILL1:
        MOVE.L    -4(A6),-(SP)
        JSR       KILLPICTURE_BODY(PC)
KILL1_EXIT:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVE.L    (SP)+,(SP)
        RTS
GetPicData:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.L    $68(A0),D0
        BNE.S     GETPICDATA_EMPTY
        JMP       StdGetPic(PC)
GETPICDATA_EMPTY:
        MOVEA.L   D0,A0
        MOVEA.L   $2C(A0),A0
        JMP       (A0)
PutPicData:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.L    $68(A0),D0
        BNE.S     PUTPICDATA_EMPTY
        JMP       StdPutPic(PC)
PUTPICDATA_EMPTY:
        MOVEA.L   D0,A0
        MOVEA.L   $30(A0),A0
        JMP       (A0)
PutPicByte:
        PEA       4(SP)
        MOVE.W    #1,-(SP)
        JSR       PutPicData(PC)
        MOVEA.L   (SP)+,A0
        TST.B     (SP)+
        JMP       (A0)
PutPicWord:
        PEA       4(SP)
        MOVE.W    #2,-(SP)
        JSR       PutPicData(PC)
        MOVEA.L   (SP)+,A0
        TST.W     (SP)+
        JMP       (A0)
PutPicLong:
        PEA       4(SP)
        MOVE.W    #4,-(SP)
        JSR       PutPicData(PC)
        MOVE.L    (SP)+,(SP)
        RTS
PutPicPat:
        MOVEA.L   (SP)+,A0
        MOVE.W    #8,-(SP)
        MOVE.L    A0,-(SP)
        JMP       PutPicData(PC)
PutPicRect:
        MOVEA.L   (SP)+,A0
        MOVEA.L   (SP)+,A1
        MOVE.B    (SP)+,D2
        MOVE.L    A0,-(SP)
        MOVE.L    (A1),D0
        MOVE.L    4(A1),D1
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVEA.L   $5C(A0),A0
        MOVEA.L   (A0),A0
        CMP.L     $44(A0),D0
        BNE.S     NOTSAME
        CMP.L     $48(A0),D1
        BNE.S     NOTSAME
        ADDQ.W    #8,D2
        MOVE.B    D2,-(SP)
        JSR       PutPicByte(PC)
        RTS
NOTSAME:
        MOVE.L    D0,$44(A0)
        MOVE.L    D1,$48(A0)
        MOVE.L    A1,-(SP)
        MOVE.W    #8,-(SP)
        MOVE.B    D2,-(SP)
        JSR       PutPicByte(PC)
        JSR       PutPicData(PC)
        RTS
PutPicRgn:
        MOVE.L    4(SP),-(SP)
        JSR       HLock_Inline(PC)
        MOVEA.L   4(SP),A0
        MOVEA.L   (A0),A0
        MOVE.L    A0,-(SP)
        MOVE.W    (A0),-(SP)
        JSR       PutPicData(PC)
        MOVE.L    4(SP),-(SP)
        JSR       HUNLOCK_POP_RTS(PC)
        MOVE.L    (SP)+,(SP)
        RTS
PutPicVerb:
        LINK.W    A6,#0
        MOVEM.L   D5-D7/A3-A4,-(SP)
        MOVEA.L   (A5),A4
        MOVEA.L   (A4),A3
        MOVEA.L   $5C(A3),A4
        MOVEA.L   (A4),A4
        MOVE.B    8(A6),D7
        CMPI.B    #1,D7
        BLT.S     FRAME1
        BEQ.W     PAINT1
        CMPI.B    #3,D7
        BEQ.W     PAINT1_EXIT
        BLT.S     ERASE1
        MOVE.L    $28(A3),D5
        MOVE.L    $2C(A3),D6
        CMP.L     $3C(A4),D5
        BNE.S     PUTPICVERB_NO
        CMP.L     $40(A4),D6
        BEQ.W     PAINT1_EXIT
PUTPICVERB_NO:
        MOVE.L    D5,$3C(A4)
        MOVE.L    D6,$40(A4)
        MOVE.B    #$0A,-(SP)
        JSR       PutPicByte(PC)
        PEA       $28(A3)
        JSR       PutPicPat(PC)
        BRA.W     PAINT1_EXIT
ERASE1:
        MOVE.L    $20(A3),D5
        MOVE.L    $24(A3),D6
        CMP.L     $A(A4),D5
        BNE.S     NEWBK
        CMP.L     $E(A4),D6
        BEQ.W     PAINT1_EXIT
NEWBK:
        MOVE.L    D5,$A(A4)
        MOVE.L    D6,$E(A4)
        MOVE.B    #2,-(SP)
        JSR       PutPicByte(PC)
        PEA       $20(A3)
        JSR       PutPicPat(PC)
        BRA.S     PAINT1_EXIT
FRAME1:
        MOVE.L    $34(A3),D6
        CMP.L     $2E(A4),D6
        BEQ.S     PAINT1
        MOVE.B    #7,-(SP)
        JSR       PutPicByte(PC)
        MOVE.L    D6,-(SP)
        JSR       PutPicLong(PC)
        MOVEA.L   $5C(A3),A4
        MOVEA.L   (A4),A4
        MOVE.L    D6,$2E(A4)
PAINT1:
        MOVE.W    $38(A3),D6
        CMP.W     $32(A4),D6
        BEQ.S     PAINT1_NO
        MOVE.B    #8,-(SP)
        JSR       PutPicByte(PC)
        MOVE.W    D6,-(SP)
        JSR       PutPicWord(PC)
        MOVEA.L   $5C(A3),A4
        MOVEA.L   (A4),A4
        MOVE.W    D6,$32(A4)
PAINT1_NO:
        MOVE.L    $3A(A3),D5
        MOVE.L    $3E(A3),D6
        CMP.L     $34(A4),D5
        BNE.S     PAINT1_NO_2
        CMP.L     $38(A4),D6
        BEQ.S     PAINT1_EXIT
PAINT1_NO_2:
        MOVE.L    D5,$34(A4)
        MOVE.L    D6,$38(A4)
        MOVE.B    #9,-(SP)
        JSR       PutPicByte(PC)
        PEA       $3A(A3)
        JSR       PutPicPat(PC)
PAINT1_EXIT:
        MOVEM.L   (SP)+,D5-D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #2,SP
        JMP       (A0)
CheckPic:
        MOVEM.L   D7,-(SP)
        MOVEA.L   (A5),A4
        MOVEA.L   (A4),A3
        TST.L     $5C(A3)
        BEQ.W     ORIGNOK_EXIT_2
        CMPI.W    #$FFFF,$42(A3)
        BLT.W     ORIGNOK_EXIT_2
        MOVEA.L   $5C(A3),A4
        MOVEA.L   (A4),A4
        MOVE.L    $50(A3),D7
        CMP.L     $54(A4),D7
        BEQ.S     CHECKPIC_NO
        MOVE.B    #$0E,-(SP)
        JSR       PutPicByte(PC)
        MOVE.L    D7,-(SP)
        JSR       PutPicLong(PC)
        MOVEA.L   $5C(A3),A4
        MOVEA.L   (A4),A4
        MOVE.L    D7,$54(A4)
CHECKPIC_NO:
        MOVE.L    $54(A3),D7
        CMP.L     $58(A4),D7
        BEQ.S     CHECKPIC_NO_2
        MOVE.B    #$0F,-(SP)
        JSR       PutPicByte(PC)
        MOVE.L    D7,-(SP)
        JSR       PutPicLong(PC)
        MOVEA.L   $5C(A3),A4
        MOVEA.L   (A4),A4
        MOVE.L    D7,$58(A4)
CHECKPIC_NO_2:
        MOVE.L    $10(A3),D0
        CMP.L     $50(A4),D0
        BEQ.S     ORIGNOK
        MOVE.W    $12(A3),D7
        SUB.W     $52(A4),D7
        ADD.W     D7,$52(A4)
        SWAP      D7
        MOVE.W    $10(A3),D7
        SUB.W     $50(A4),D7
        ADD.W     D7,$50(A4)
        MOVE.B    #$0C,-(SP)
        JSR       PutPicByte(PC)
        MOVE.L    D7,-(SP)
        JSR       PutPicLong(PC)
        MOVEA.L   $5C(A3),A4
        MOVEA.L   (A4),A4
ORIGNOK:
        CLR.B     -(SP)
        MOVE.L    $1C(A3),-(SP)
        MOVE.L    6(A4),-(SP)
        JSR       EqualRgn(PC)
        TST.B     (SP)+
        BNE.S     CLIPOK
        MOVE.L    $1C(A3),-(SP)
        MOVE.L    6(A4),-(SP)
        MOVE.B    #1,-(SP)
        JSR       PutPicByte(PC)
        MOVE.L    $1C(A3),-(SP)
        JSR       PutPicRgn(PC)
        JSR       CopyRgn(PC)
CLIPOK:
        MOVEA.L   (A5),A4
        MOVEQ     #1,D0
ORIGNOK_EXIT_2:
        MOVEM.L   (SP)+,D7
        RTS
ScalePt:
        LINK.W    A6,#0
        MOVEM.L   D0-D6/A0-A2,-(SP)
        MOVEA.L   $10(A6),A0
        MOVEA.L   $C(A6),A1
        MOVEA.L   8(A6),A2
        BSR.S     SCALEPT_CONT
        ADDQ.W    #2,A0
        ADDQ.W    #2,A1
        ADDQ.W    #2,A2
        BSR.S     SCALEPT_CONT
        MOVEM.L   (SP)+,D0-D6/A0-A2
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000C,SP
        JMP       (A0)
SCALEPT_CONT:
        MOVE.W    4(A1),D3
        SUB.W     (A1),D3
        MOVE.W    4(A2),D2
        SUB.W     (A2),D2
        CMP.W     D2,D3
        BEQ.S     SCDONE
        MOVE.W    D3,D1
        LSR.W     #1,D1
        EXT.L     D1
        MOVE.W    (A0),D0
        BGT.S     POS
        CLR.W     (A0)
        RTS
POS:
        MULU.W    D2,D0
        ADD.L     D1,D0
        DIVU.W    D3,D0
        BNE.S     MINSIZE_EMPTY
        MOVEQ     #1,D0
MINSIZE_EMPTY:
        MOVE.W    D0,(A0)
SCDONE:
        RTS
MapPt:
        LINK.W    A6,#0
        MOVEM.L   D0-D6/A0-A2,-(SP)
        MOVEA.L   $10(A6),A0
        MOVEA.L   $C(A6),A1
        MOVEA.L   8(A6),A2
        BSR.S     MAP1
        ADDQ.W    #2,A0
        ADDQ.W    #2,A1
        ADDQ.W    #2,A2
        BSR.S     MAP1
        MOVEM.L   (SP)+,D0-D6/A0-A2
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000C,SP
        JMP       (A0)
MAP1:
        MOVE.W    (A1),D2
        MOVE.W    4(A1),D3
        SUB.W     D2,D3
        MOVE.W    (A2),D4
        MOVE.W    4(A2),D5
        SUB.W     D4,D5
        MOVE.W    (A0),D0
        SUB.W     D2,D0
        CMP.W     D3,D5
        BEQ.S     NOTNEG_SKIP
        MOVE.W    D3,D1
        LSR.W     #1,D1
        EXT.L     D1
        MOVE.W    D0,D2
        BPL.S     NOTNEG
        NEG.W     D0
NOTNEG:
        MULU.W    D5,D0
        ADD.L     D1,D0
        DIVU.W    D3,D0
        TST.W     D2
        BPL.S     NOTNEG_SKIP
        NEG.W     D0
NOTNEG_SKIP:
        ADD.W     D4,D0
        MOVE.W    D0,(A0)
        RTS
MapRect:
        MOVE.L    $C(SP),-(SP)
        MOVE.L    $C(SP),-(SP)
        MOVE.L    $C(SP),-(SP)
        JSR       MapPt(PC)
        ADDQ.L    #4,$C(SP)
        JMP       MapPt(PC)
