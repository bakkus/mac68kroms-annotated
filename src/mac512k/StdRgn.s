; StdRgn.s
; Regions: frame, paint, and geometry
; $008D18-$00944A

StdRgn:
        LINK.W    A6,#0
        MOVEM.L   D6-D7/A2-A4,-(SP)
        MOVE.B    $C(A6),D7
        JSR       CheckPic(PC)
        BLE.W     STDRGN_NOTPIC
        MOVE.B    D7,-(SP)
        JSR       PutPicVerb(PC)
        MOVE.W    #$0080,D0
        ADD.W     D7,D0
        MOVE.B    D0,-(SP)
        JSR       PutPicByte(PC)
        MOVE.L    8(A6),-(SP)
        JSR       PutPicRgn(PC)
STDRGN_NOTPIC:
        MOVE.L    8(A6),-(SP)
        JSR       PushVerb(PC)
        TST.B     D7
        BNE.S     STDRGN_NOTPIC_NO_2
        TST.L     $60(A3)
        BEQ.S     STDRGN_NOTPIC_NO
        MOVE.L    8(A6),-(SP)
        MOVE.L    -$94(A4),-(SP)
        PEA       -$96(A4)
        PEA       -$98(A4)
        JSR       PutRgn(PC)
STDRGN_NOTPIC_NO:
        JSR       FrRgn(PC)
        BRA.S     STDRGN_NOTPIC_CONT
STDRGN_NOTPIC_NO_2:
        JSR       DrawRgn(PC)
STDRGN_NOTPIC_CONT:
        MOVEM.L   (SP)+,D6-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP
        JMP       (A0)
CallRgn:
        MOVEA.L   (SP)+,A0
        MOVEA.L   (SP)+,A1
        MOVE.B    D0,-(SP)
        MOVE.L    A1,-(SP)
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.L    $68(A0),D0
        LEA       StdRgn(PC),A0
        BEQ.S     CALLRGN_USESTD
        MOVEA.L   D0,A0
        MOVEA.L   $1C(A0),A0
CALLRGN_USESTD:
        JMP       (A0)
FrameRgn:
        MOVEQ     #0,D0
        JMP       CallRgn(PC)
PaintRgn:
        MOVEQ     #1,D0
        JMP       CallRgn(PC)
EraseRgn:
        MOVEQ     #2,D0
        JMP       CallRgn(PC)
InverRgn:
        MOVEQ     #3,D0
        JMP       CallRgn(PC)
FillRgn:
        MOVEA.L   (SP)+,A0
        MOVEA.L   (SP)+,A1
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        LEA       $28(A0),A0
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (A1)+,(A0)+
        MOVEQ     #4,D0
        JMP       CallRgn(PC)
DrawRgn:
        LINK.W    A6,#0
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        TST.W     $42(A0)
        BMI.S     DRAWRGN_EXIT_2
        PEA       2(A0)
        MOVE.L    (SP),-(SP)
        PEA       8(A0)
        MOVE.L    (SP),-(SP)
        MOVE.W    $C(A6),-(SP)
        MOVE.L    8(A6),-(SP)
        MOVE.L    $1C(A0),-(SP)
        MOVE.L    $18(A0),-(SP)
        MOVE.L    $E(A6),-(SP)
        JSR       RgnBlt(PC)
DRAWRGN_EXIT_2:
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000A,SP
        JMP       (A0)
FrRgn:
        LINK.W    A6,#0
        MOVEM.L   D7/A3-A4,-(SP)
        MOVEA.L   (A5),A4
        MOVEA.L   (A4),A3
        TST.W     $42(A3)
        BMI.W     FRRGN_CONT
        MOVEA.L   $E(A6),A0
        MOVEA.L   (A0),A0
        CMPI.W    #$000A,(A0)
        BNE.S     FRRGN_NOTRECT
        PEA       2(A0)
        JSR       FrRect(PC)
        BRA.S     FRRGN_CONT
FRRGN_NOTRECT:
        CLR.L     -(SP)
        JSR       NewRgn(PC)
        MOVE.L    (SP)+,D7
        MOVE.L    $E(A6),-(SP)
        MOVE.L    D7,-(SP)
        JSR       CopyRgn(PC)
        MOVE.L    D7,-(SP)
        MOVE.L    $34(A3),-(SP)
        JSR       InsetRgn(PC)
        MOVE.L    $E(A6),-(SP)
        MOVE.L    D7,-(SP)
        MOVE.L    D7,-(SP)
        JSR       DiffRgn(PC)
        MOVE.L    D7,-(SP)
        MOVE.W    $C(A6),-(SP)
        MOVE.L    8(A6),-(SP)
        JSR       DrawRgn(PC)
        MOVE.L    D7,-(SP)
        JSR       DisposRgn(PC)
FRRGN_CONT:
        MOVEM.L   (SP)+,D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000A,SP
        JMP       (A0)
NewRgn:
        MOVEM.L   D3/A2,-(SP)
        CLR.L     -(SP)
        MOVE.W    #$000A,-(SP)
        JSR       NewHandle_Inline(PC)
        MOVEA.L   (SP)+,A0
        MOVEM.L   (SP)+,D3/A2
        MOVE.L    A0,4(SP)
        MOVEA.L   (A0),A0
        MOVE.W    #$000A,(A0)+
        CLR.L     (A0)+
        CLR.L     (A0)+
        RTS
DisposRgn:
        MOVEA.L   (SP)+,A0
        MOVEA.L   (SP)+,A1
        MOVEM.L   D3/A0/A2,-(SP)
        MOVE.L    A1,-(SP)
        JSR       KILLPICTURE_BODY(PC)
        MOVEM.L   (SP)+,D3/A0/A2
        JMP       (A0)
OpenRgn:
        MOVEM.L   D3/A2-A4,-(SP)
        MOVEA.L   (A5),A4
        MOVEA.L   (A4),A0
        MOVE.L    #$1,$60(A0)
        CLR.W     -$96(A4)
        CLR.L     -(SP)
        MOVE.W    #$0100,-(SP)
        MOVE.W    (SP),-$98(A4)
        JSR       NewHandle_Inline(PC)
        MOVE.L    (SP)+,-$94(A4)
        JSR       HidePen(PC)
        MOVEM.L   (SP)+,D3/A2-A4
        RTS
CloseRgn:
        LINK.W    A6,#-2
        MOVEM.L   D3/A2-A4,-(SP)
        MOVEA.L   (A5),A4
        MOVEA.L   (A4),A0
        TST.L     $60(A0)
        BEQ.S     CLOSERGN_EXIT
        CLR.L     $60(A0)
        JSR       ShowPen(PC)
        MOVE.W    -$96(A4),D0
        LSR.W     #2,D0
        MOVE.W    D0,-2(A6)
        MOVEA.L   -$94(A4),A3
        MOVE.L    (A3),-(SP)
        MOVE.W    D0,-(SP)
        JSR       SortPoints(PC)
        MOVE.L    (A3),-(SP)
        PEA       -2(A6)
        JSR       CullPoints(PC)
        MOVE.L    A3,-(SP)
        MOVE.W    -2(A6),-(SP)
        MOVE.L    8(A6),-(SP)
        JSR       PackRgn(PC)
        MOVE.L    A3,-(SP)
        JSR       KILLPICTURE_BODY(PC)
CLOSERGN_EXIT:
        MOVEM.L   (SP)+,D3/A2-A4
        UNLK      A6
        MOVE.L    (SP)+,(SP)
        RTS
CopyRgn:
        LINK.W    A6,#0
        MOVEA.L   $C(A6),A0
        MOVEA.L   8(A6),A1
        CMPA.L    A0,A1
        BEQ.S     COPYRGN_EXIT
        MOVEA.L   (A0),A0
        MOVEA.L   (A1),A1
        MOVE.W    (A0),D0
        CMP.W     (A1),D0
        BEQ.S     COPYRGN_OK
        MOVEM.L   D0/D3/A2,-(SP)
        MOVE.L    8(A6),-(SP)
        MOVE.W    D0,-(SP)
        JSR       SetHSize(PC)
        MOVEM.L   (SP)+,D0/D3/A2
        MOVEA.L   $C(A6),A0
        MOVEA.L   8(A6),A1
        MOVEA.L   (A0),A0
        MOVEA.L   (A1),A1
COPYRGN_OK:
        LSR.W     #2,D0
        BCC.S     COPYRGN_OK_2
        MOVE.W    (A0)+,(A1)+
        BRA.S     COPYRGN_OK_2
COPYRGN_LOOP:
        MOVE.L    (A0)+,(A1)+
COPYRGN_OK_2:
        DBF       D0,COPYRGN_LOOP
COPYRGN_EXIT:
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        JMP       (A0)
SetEmptyRgn:
        MOVEA.L   (SP)+,A0
        CLR.L     -(SP)
        CLR.L     -(SP)
        MOVE.L    A0,-(SP)
        JMP       SetRecRgn(PC)
SetRecRgn:
        LINK.W    A6,#0
        MOVEM.L   D3/A2,-(SP)
        MOVEA.L   $10(A6),A0
        MOVEA.L   (A0),A1
        CMPI.W    #$000A,(A1)
        BEQ.S     SETRECTRGN_OK
        MOVE.L    A0,-(SP)
        MOVE.W    #$000A,-(SP)
        JSR       SetHSize(PC)
        MOVEA.L   $10(A6),A0
        MOVEA.L   (A0),A1
        MOVE.W    #$000A,(A1)
SETRECTRGN_OK:
        MOVE.L    $C(A6),2(A1)
        MOVE.L    8(A6),6(A1)
        MOVE.W    4(A1),D0
        CMP.W     8(A1),D0
        BGE.S     SETRECTRGN_EMPTY
        MOVE.W    2(A1),D0
        CMP.W     6(A1),D0
        BLT.S     SETRECTRGN_DONE
SETRECTRGN_EMPTY:
        CLR.L     2(A1)
        CLR.L     6(A1)
SETRECTRGN_DONE:
        MOVEM.L   (SP)+,D3/A2
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000C,SP
        JMP       (A0)
RectRgn:
        MOVEA.L   (SP)+,A0
        MOVEA.L   (SP)+,A1
        MOVE.L    (A1)+,-(SP)
        MOVE.L    (A1)+,-(SP)
        MOVE.L    A0,-(SP)
        JMP       SetRecRgn(PC)
OfsetRgn:
        MOVEA.L   (SP)+,A1
        MOVE.W    (SP)+,D1
        MOVE.W    (SP)+,D0
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A0),A0
        ADDQ.W    #2,A0
        ADD.W     D1,(A0)+
        ADD.W     D0,(A0)+
        ADD.W     D1,(A0)+
        ADD.W     D0,(A0)+
        CMPI.W    #$000A,-$A(A0)
        BEQ.S     OFFSETRGN_NXTHOR_DONE
OFFSETRGN_LOOP:
        ADD.W     D1,(A0)+
OFFSETRGN_NXTHOR:
        ADD.W     D0,(A0)+
        ADD.W     D0,(A0)+
        CMPI.W    #$7FFF,(A0)
        BNE.S     OFFSETRGN_NXTHOR
        ADDQ.W    #2,A0
        CMPI.W    #$7FFF,(A0)
        BNE.S     OFFSETRGN_LOOP
OFFSETRGN_NXTHOR_DONE:
        JMP       (A1)
InsetRgn:
        LINK.W    A6,#0
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVE.L    8(A6),D6
        BEQ.W     SWAP2_CONT
        MOVEA.L   $C(A6),A4
        MOVEA.L   (A4),A3
        MOVE.W    (A3)+,D7
        CMPI.W    #$000A,D7
        BNE.S     INSETRGN_NOTRECT
        MOVE.L    A3,-(SP)
        MOVE.L    D6,-(SP)
        JSR       InsetRect(PC)
        MOVE.W    2(A3),D0
        CMP.W     6(A3),D0
        BGE.S     INSETRGN_EMPTY
        MOVE.W    (A3),D0
        CMP.W     4(A3),D0
        BLT.W     SWAP2_CONT
INSETRGN_EMPTY:
        CLR.L     (A3)+
        CLR.L     (A3)+
        BRA.W     SWAP2_CONT
INSETRGN_NOTRECT:
        ADD.W     D7,D7
        CLR.L     -(SP)
        MOVE.W    D7,-(SP)
        JSR       NewHandle_Inline(PC)
        MOVEA.L   (SP)+,A3
        BSR.S     HINSET
        SWAP      D6
        BSR.S     HINSET
        BRA.W     INSETRGN_FINISH
HINSET:
        CLR.W     -(SP)
        MOVE.L    A4,-(SP)
        MOVE.L    A4,-(SP)
        MOVE.L    A3,-(SP)
        MOVE.W    D7,-(SP)
        MOVE.W    #8,-(SP)
        MOVE.W    D6,-(SP)
        ST.B      -(SP)
        JSR       RgnOp(PC)
        MOVE.W    (SP)+,D5
        MOVEA.L   (A3),A0
        MOVE.W    D5,D1
        BRA.S     SWAP2
SWAPLP:
        MOVE.L    (A0),D0
        SWAP      D0
        MOVE.L    D0,(A0)+
SWAP2:
        DBF       D1,SWAPLP
        MOVE.L    (A3),-(SP)
        MOVE.W    D5,-(SP)
        JSR       SortPoints(PC)
        MOVE.L    A3,-(SP)
        MOVE.W    D5,-(SP)
        MOVE.L    A4,-(SP)
        JSR       PackRgn(PC)
        RTS
INSETRGN_FINISH:
        MOVE.L    A3,-(SP)
        JSR       KILLPICTURE_BODY(PC)
SWAP2_CONT:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        JMP       (A0)
EmptyRgn:
        MOVEA.L   (SP)+,A0
        MOVEA.L   (SP)+,A1
        MOVEA.L   (A1),A1
        PEA       2(A1)
        MOVE.L    A0,-(SP)
        JMP       EmptyRect(PC)
EqualRgn:
        MOVEA.L   4(SP),A0
        MOVEA.L   8(SP),A1
        CMPA.L    A0,A1
        BEQ.S     EQUALRGN_LOOP2_OK
        MOVEA.L   (A0),A0
        MOVEA.L   (A1),A1
        MOVE.W    (A0),D0
        MOVE.W    D0,D1
        LSR.W     #2,D1
        SUBQ.W    #1,D1
EQUALRGN_LOOP:
        CMPM.L    (A0)+,(A1)+
        DBNE      D1,EQUALRGN_LOOP
        BNE.S     EQUALRGN_LOOP2_CONT
        ANDI.W    #3,D0
        BEQ.S     EQUALRGN_LOOP2_OK
EQUALRGN_LOOP2:
        CMPM.B    (A0)+,(A1)+
        BNE.S     EQUALRGN_LOOP2_CONT
        SUBQ.W    #1,D0
        BNE.S     EQUALRGN_LOOP2
EQUALRGN_LOOP2_OK:
        MOVE.B    #1,$C(SP)
        BRA.S     EQUALRGN_DONE
EQUALRGN_LOOP2_CONT:
        CLR.B     $C(SP)
EQUALRGN_DONE:
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        JMP       (A0)
SectRgn:
        MOVEQ     #0,D0
        JMP       DoRgnOp(PC)
UnionRgn:
        MOVEQ     #4,D0
        JMP       DoRgnOp(PC)
DiffRgn:
        MOVEQ     #2,D0
        JMP       DoRgnOp(PC)
XorRgn:
XOrRgn:
        MOVEQ     #6,D0
        JMP       DoRgnOp(PC)
DoRgnOp:
        LINK.W    A6,#-8
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVE.W    D0,D5
        MOVEA.L   $10(A6),A2
        MOVEA.L   $C(A6),A3
        MOVEA.L   8(A6),A4
        CLR.B     -(SP)
        MOVE.L    A2,-(SP)
        MOVE.L    A3,-(SP)
        JSR       EqualRgn(PC)
        TST.B     (SP)+
        BEQ.S     XORRGN_NOTSAME
        ANDI.W    #2,D5
        BNE.S     XORRGN_ZERO
XORRGN_COPY:
        MOVE.L    A2,-(SP)
        MOVE.L    A4,-(SP)
        JSR       CopyRgn(PC)
        BRA.W     JDONE_DONE
XORRGN_ZERO:
        MOVE.L    A4,-(SP)
        JSR       SetEmptyRgn(PC)
        BRA.W     JDONE_DONE
XORRGN_NOTSAME:
        MOVEA.L   (A2),A0
        MOVEA.L   (A3),A1
        CMPI.W    #2,D5
        BGT.S     UNIXOR
        BLT.S     BBOXES
        MOVE.W    4(A1),D0
        CMP.W     8(A1),D0
        BGE.S     XORRGN_COPY
BBOXES:
        PEA       2(A0)
        PEA       2(A1)
        MOVE.W    #2,-(SP)
        PEA       -8(A6)
        JSR       RSect(PC)
        BNE.S     BBOXES_EMPTY
        TST.W     D5
        BEQ.S     XORRGN_ZERO
        BRA.S     XORRGN_COPY
BBOXES_EMPTY:
        MOVEA.L   (A2),A0
        MOVEA.L   (A3),A1
        TST.W     D5
        BNE.S     JDONE_NO_2
        CMPI.W    #$000A,(A0)
        BNE.S     JDONE_NO_2
        CMPI.W    #$000A,(A1)
        BNE.S     JDONE_NO_2
        MOVE.L    A4,-(SP)
        PEA       -8(A6)
        JSR       RectRgn(PC)
        BRA.W     JDONE_DONE
UNIXOR:
        MOVE.W    4(A1),D0
        CMP.W     8(A1),D0
        BGE.S     XORRGN_COPY
        MOVE.W    4(A0),D0
        CMP.W     8(A0),D0
        BLT.S     JDONE_NO_2
        MOVEA.L   A3,A2
        BRA.W     XORRGN_COPY
JDONE_NO_2:
        MOVE.W    (A0),D4
        ADD.W     (A1),D4
        ADD.W     D4,D4
        CLR.L     -(SP)
        MOVE.W    D4,-(SP)
        JSR       NewHandle_Inline(PC)
        MOVEA.L   (SP)+,A3
        CLR.W     -(SP)
        MOVE.L    $10(A6),-(SP)
        MOVE.L    $C(A6),-(SP)
        MOVE.L    A3,-(SP)
        MOVE.W    D4,-(SP)
        MOVE.W    D5,-(SP)
        CLR.W     -(SP)
        ST.B      -(SP)
        JSR       RgnOp(PC)
        MOVE.W    (SP)+,D6
        MOVE.L    A3,-(SP)
        MOVE.W    D6,-(SP)
        MOVE.L    A4,-(SP)
        JSR       PackRgn(PC)
        MOVE.L    A3,-(SP)
        JSR       KILLPICTURE_BODY(PC)
JDONE_DONE:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000C,SP
        JMP       (A0)
PtInRgn:
        LINK.W    A6,#0
        MOVE.L    D3,-(SP)
        MOVE.W    $E(A6),D1
        MOVE.W    $C(A6),D2
        CLR.W     D3
        MOVEA.L   8(A6),A0
        MOVEA.L   (A0),A0
        CMP.W     4(A0),D1
        BLT.S     NEXTHOR_EXIT
        CMP.W     8(A0),D1
        BGE.S     NEXTHOR_EXIT
        CMP.W     2(A0),D2
        BLT.S     NEXTHOR_EXIT
        CMP.W     6(A0),D2
        BGE.S     NEXTHOR_EXIT
        CMPI.W    #$000A,(A0)
        BNE.S     PTINRGN_NO
        NOT.W     D3
        BRA.S     NEXTHOR_EXIT
PTINRGN_NO:
        LEA       $A(A0),A0
PTINRGN_NEXT:
        CMP.W     (A0)+,D2
        BLT.S     NEXTHOR_EXIT
NEXTHOR:
        MOVE.W    (A0)+,D0
        CMPI.W    #$7FFF,D0
        BEQ.S     PTINRGN_NEXT
        CMP.W     D1,D0
        BGT.S     NEXTHOR
        NOT.W     D3
        BRA.S     NEXTHOR
NEXTHOR_EXIT:
        NEG.B     D3
        MOVE.B    D3,$10(A6)
        MOVE.L    (SP)+,D3
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        JMP       (A0)
RectInRgn:
        LINK.W    A6,#-$24
        MOVEM.L   D0-D7/A1-A5,-(SP)
        MOVE.L    SP,-$C(A6)
        CLR.B     $10(A6)
        MOVEA.L   8(A6),A1
        MOVEA.L   (A1),A1
        MOVE.L    $C(A6),-(SP)
        PEA       2(A1)
        MOVE.W    #2,-(SP)
        PEA       -8(A6)
        JSR       RSect(PC)
        BEQ.W     TRUE_EXIT
        CMPI.W    #$000A,(A1)
        BEQ.W     TRUE
        MOVEA.L   A1,A0
        LEA       -$24(A6),A1
        MOVE.W    -6(A6),D0
        MOVE.W    -2(A6),D1
        MOVE.W    D0,D2
        JSR       InitRgn(PC)
        MOVE.W    $14(A1),D5
        LSR.W     #5,D5
        MOVE.W    -8(A6),D0
        JSR       SeekRgn(PC)
        MOVE.W    -4(A6),D6
TESTBUF:
        MOVEA.L   8(A1),A0
        MOVE.W    D5,D0
NXTLONG:
        TST.L     (A0)+
        DBNE      D0,NXTLONG
        BNE.S     TRUE
        MOVE.W    $10(A1),D0
        CMP.W     D0,D6
        BLE.S     TRUE_EXIT
        JSR       SeekRgn(PC)
        BRA.S     TESTBUF
TRUE:
        ADDQ.B    #1,$10(A6)
TRUE_EXIT:
        MOVEA.L   -$C(A6),SP
        MOVEM.L   (SP)+,D0-D7/A1-A5
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        JMP       (A0)
TrimRect:
        LINK.W    A6,#-$2A
        MOVEM.L   D0-D7/A1-A4,-(SP)
        CLR.B     $10(A6)
        LEA       -$18(A6),A0
        MOVE.L    A0,-$1C(A6)
        LEA       -$26(A6),A1
        MOVE.L    A1,-$2A(A6)
        MOVE.W    #$000A,(A1)+
        MOVEA.L   8(A6),A0
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        CLR.W     -(SP)
        MOVE.L    $C(A6),-(SP)
        PEA       -$2A(A6)
        PEA       -$1C(A6)
        MOVE.W    #$0018,-(SP)
        CLR.L     -(SP)
        CLR.B     -(SP)
        JSR       RgnOp(PC)
        MOVEA.L   8(A6),A0
        CMPI.W    #4,(SP)+
        BGT.S     TRIMRECT_RETURN
        BLT.S     TRIMRECT_CLR
        MOVE.L    -$18(A6),(A0)+
        MOVE.L    -$C(A6),(A0)+
        BRA.S     TRIMRECT_SET
TRIMRECT_CLR:
        CLR.L     (A0)+
        CLR.L     (A0)+
TRIMRECT_SET:
        ADDQ.B    #1,$10(A6)
TRIMRECT_RETURN:
        MOVEM.L   (SP)+,D0-D7/A1-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        JMP       (A0)
MapRgn:
        LINK.W    A6,#-6
        MOVEM.L   D3/D6-D7/A2-A4,-(SP)
        MOVEA.L   $C(A6),A0
        MOVEA.L   8(A6),A1
        CMPM.L    (A0)+,(A1)+
        BNE.S     MAPRGN_NO
        CMPM.L    (A0)+,(A1)+
        BEQ.W     PLUS_5_CONT
MAPRGN_NO:
        MOVEA.L   $10(A6),A4
        MOVEA.L   (A4),A0
        CMPI.W    #$000A,(A0)
        BNE.S     MAPRGN_NO_2
        PEA       2(A0)
        MOVE.L    $C(A6),-(SP)
        MOVE.L    8(A6),-(SP)
        JSR       MapRect(PC)
        BRA.S     PLUS_5_CONT
MAPRGN_NO_2:
        CLR.L     -(SP)
        MOVE.W    #$0100,-(SP)
        JSR       NewHandle_Inline(PC)
        MOVEA.L   (SP)+,A3
        CLR.W     -2(A6)
        MOVE.W    #$0100,-4(A6)
        MOVE.L    A4,-(SP)
        MOVE.L    A3,-(SP)
        PEA       -2(A6)
        PEA       -4(A6)
        JSR       PutRgn(PC)
        MOVE.W    -2(A6),D7
        LSR.W     #2,D7
        MOVE.W    D7,D6
        MOVEA.L   (A3),A2
        BRA.S     MAPRGN_LOOP_2
MAPRGN_LOOP:
        MOVE.L    A2,-(SP)
        MOVE.L    $C(A6),-(SP)
        MOVE.L    8(A6),-(SP)
        JSR       MapPt(PC)
        ADDQ.L    #4,A2
MAPRGN_LOOP_2:
        DBF       D6,MAPRGN_LOOP
        MOVE.L    (A3),-(SP)
        MOVE.W    D7,-(SP)
        JSR       SortPoints(PC)
        MOVE.L    (A3),-(SP)
        MOVE.W    D7,-6(A6)
        PEA       -6(A6)
        JSR       CullPoints(PC)
        MOVE.L    A3,-(SP)
        MOVE.W    -6(A6),-(SP)
        MOVE.L    A4,-(SP)
        JSR       PackRgn(PC)
        MOVE.L    A3,-(SP)
        JSR       KILLPICTURE_BODY(PC)
PLUS_5_CONT:
        MOVEM.L   (SP)+,D3/D6-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000C,SP
        JMP       (A0)
