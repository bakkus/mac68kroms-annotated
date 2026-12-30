; StdPoly.s
; Polygons
; $008A94-$008D18

StdPoly:
        LINK.W    A6,#-8
        MOVEM.L   D5-D7/A2-A4,-(SP)
        MOVE.B    $C(A6),D7
        JSR       CheckPic(PC)
        BLE.W     STDPOLY_NOTPIC
        MOVE.B    D7,-(SP)
        JSR       PutPicVerb(PC)
        MOVEQ     #112,D0
        ADD.W     D7,D0
        MOVE.B    D0,-(SP)
        JSR       PutPicByte(PC)
        MOVE.L    8(A6),-(SP)
        JSR       PutPicRgn(PC)
STDPOLY_NOTPIC:
        MOVEA.L   8(A6),A2
        TST.B     D7
        BNE.S     STDPOLY_NOTFR
        MOVE.L    A2,-(SP)
        JSR       FrPoly(PC)
        BRA.S     STDRGN_GOHOME
STDPOLY_NOTFR:
        MOVEA.L   (A2),A0
        PEA       2(A0)
        MOVEA.L   $18(A3),A0
        MOVEA.L   (A0),A0
        PEA       2(A0)
        MOVEA.L   $1C(A3),A0
        MOVEA.L   (A0),A0
        PEA       2(A0)
        MOVE.W    #3,-(SP)
        PEA       -8(A6)
        JSR       RSect(PC)
        BEQ.S     STDRGN_GOHOME
        MOVE.L    A2,-(SP)
        JSR       PushVerb(PC)
        JSR       DrawPoly(PC)
STDRGN_GOHOME:
        MOVEM.L   (SP)+,D5-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP
        JMP       (A0)
CallPoly:
        MOVEA.L   (SP)+,A0
        MOVEA.L   (SP)+,A1
        MOVE.B    D0,-(SP)
        MOVE.L    A1,-(SP)
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.L    $68(A0),D0
        LEA       StdPoly(PC),A0
        BEQ.S     CALLPOLY_USESTD
        MOVEA.L   D0,A0
        MOVEA.L   $18(A0),A0
CALLPOLY_USESTD:
        JMP       (A0)
FramePoly:
        MOVEQ     #0,D0
        JMP       CallPoly(PC)
PaintPoly:
        MOVEQ     #1,D0
        JMP       CallPoly(PC)
ErasePoly:
        MOVEQ     #2,D0
        JMP       CallPoly(PC)
InvertPoly:
        MOVEQ     #3,D0
        JMP       CallPoly(PC)
FillPoly:
        MOVEA.L   (SP)+,A0
        MOVEA.L   (SP)+,A1
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        LEA       $28(A0),A0
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (A1)+,(A0)+
        MOVEQ     #4,D0
        JMP       CallPoly(PC)
OpenPoly:
        JSR       HidePen(PC)
        CLR.L     -(SP)
        MOVE.W    #$008A,-(SP)
        JSR       NewHandle_Inline(PC)
        MOVEA.L   (SP)+,A1
        MOVE.L    A1,4(SP)
        MOVEA.L   (A5),A0
        MOVE.L    A1,-$A2(A0)
        MOVE.W    #$008A,-$A4(A0)
        MOVEA.L   (A0),A0
        MOVE.L    #$1,$64(A0)
        MOVEA.L   (A1),A1
        MOVE.W    #$000A,(A1)+
        CLR.L     (A1)+
        CLR.L     (A1)+
        RTS
ClosePoly:
ClosePgon:
        MOVEM.L   D3-D7/A4,-(SP)
        MOVEA.L   (A5),A4
        MOVEA.L   (A4),A0
        CLR.L     $64(A0)
        MOVEA.L   -$A2(A4),A4
        MOVEA.L   (A4),A0
        MOVE.W    (A0)+,D7
        CLR.L     (A0)+
        CLR.L     (A0)+
        MOVE.W    D7,D6
        SUBI.W    #$000A,D6
        LSR.W     #2,D6
        BEQ.S     EMPTY
        MOVE.W    (A0)+,D1
        MOVE.W    D1,D2
        MOVE.W    (A0)+,D3
        MOVE.W    D3,D4
        SUBQ.W    #1,D6
        BRA.S     RIGHTOK
CLOSEPOLY_NEXTPT:
        MOVE.W    (A0)+,D0
        CMP.W     D1,D0
        BGE.S     CLOSEPOLY_TOPOK
        MOVE.W    D0,D1
CLOSEPOLY_TOPOK:
        CMP.W     D2,D0
        BLE.S     CLOSEPOLY_BOTOK
        MOVE.W    D0,D2
CLOSEPOLY_BOTOK:
        MOVE.W    (A0)+,D0
        CMP.W     D3,D0
        BGE.S     CLOSEPOLY_LEFTOK
        MOVE.W    D0,D3
CLOSEPOLY_LEFTOK:
        CMP.W     D4,D0
        BLE.S     RIGHTOK
        MOVE.W    D0,D4
RIGHTOK:
        DBF       D6,CLOSEPOLY_NEXTPT
        MOVEA.L   (A4),A0
        LEA       2(A0),A0
        MOVE.W    D1,(A0)+
        MOVE.W    D3,(A0)+
        MOVE.W    D2,(A0)+
        MOVE.W    D4,(A0)+
EMPTY:
        MOVE.L    A4,-(SP)
        MOVE.W    D7,-(SP)
        JSR       SetHSize(PC)
        JSR       ShowPen(PC)
        MOVEM.L   (SP)+,D3-D7/A4
        RTS
KillPoly:
        JMP       DisposRgn(PC)
OffsetPoly:
        MOVEA.L   (SP)+,A0
        MOVE.W    (SP)+,D0
        MOVE.W    (SP)+,D1
        MOVEA.L   (SP)+,A1
        MOVEA.L   (A1),A1
        MOVE.W    (A1)+,D2
        SUBQ.W    #2,D2
        LSR.W     #2,D2
        SUBQ.W    #1,D2
OFFSETPOLY_NEXTPT:
        ADD.W     D0,(A1)+
        ADD.W     D1,(A1)+
        DBF       D2,OFFSETPOLY_NEXTPT
        JMP       (A0)
MapPoly:
        LINK.W    A6,#0
        MOVEM.L   D7/A2-A4,-(SP)
        MOVEA.L   $C(A6),A2
        MOVEA.L   8(A6),A3
        MOVE.L    (A2),D0
        CMP.L     (A3),D0
        BNE.S     MAPPOLY_CONT
        MOVE.L    4(A2),D0
        CMP.L     4(A3),D0
        BEQ.S     MAPPOLY_NEXTPT_CONT_2
MAPPOLY_CONT:
        MOVEA.L   $10(A6),A4
        MOVEA.L   (A4),A4
        PEA       2(A4)
        MOVE.L    A2,-(SP)
        MOVE.L    A3,-(SP)
        JSR       MapRect(PC)
        MOVE.W    (A4),D7
        SUBI.W    #$000A,D7
        LSR.W     #2,D7
        ADDA.W    #$000A,A4
        BRA.S     MAPPOLY_NEXTPT_CONT
MAPPOLY_NEXTPT:
        MOVE.L    A4,-(SP)
        MOVE.L    A2,-(SP)
        MOVE.L    A3,-(SP)
        JSR       MapPt(PC)
        ADDQ.W    #4,A4
MAPPOLY_NEXTPT_CONT:
        DBF       D7,MAPPOLY_NEXTPT
MAPPOLY_NEXTPT_CONT_2:
        MOVEM.L   (SP)+,D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000C,SP
        JMP       (A0)
FrPoly:
        LINK.W    A6,#0
        MOVEM.L   D6-D7/A4,-(SP)
        MOVEA.L   8(A6),A4
        MOVEA.L   (A4),A0
        MOVE.W    (A0),D7
        SUBI.W    #$000A,D7
        LSR.W     #2,D7
        BEQ.S     FRPOLY_CONT_2
        MOVE.L    $A(A0),-(SP)
        JSR       MoveTo(PC)
        MOVEQ     #14,D6
        SUBQ.W    #1,D7
        BRA.S     FRPOLY_CONT
FRPOLY_LOOP:
        MOVEA.L   (A4),A0
        MOVE.L    0(A0,D6.W),-(SP)
        ADDQ.W    #4,D6
        JSR       DoLine(PC)
FRPOLY_CONT:
        DBF       D7,FRPOLY_LOOP
FRPOLY_CONT_2:
        MOVEM.L   (SP)+,D6-D7/A4
        UNLK      A6
        MOVE.L    (SP)+,(SP)
        RTS
DrawPoly:
        LINK.W    A6,#0
        MOVE.L    A4,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        TST.W     $42(A0)
        BMI.S     DRAWPOLY_CONT
        JSR       OpenRgn(PC)
        MOVE.L    $E(A6),-(SP)
        JSR       FrPoly(PC)
        MOVEA.L   $E(A6),A0
        MOVEA.L   (A0),A0
        MOVE.L    $A(A0),-(SP)
        JSR       DoLine(PC)
        CLR.L     -(SP)
        JSR       NewRgn(PC)
        MOVEA.L   (SP),A4
        JSR       CloseRgn(PC)
        MOVE.L    A4,-(SP)
        MOVE.W    $C(A6),-(SP)
        MOVE.L    8(A6),-(SP)
        JSR       DrawRgn(PC)
        MOVE.L    A4,-(SP)
        JSR       DisposRgn(PC)
DRAWPOLY_CONT:
        MOVEM.L   (SP)+,A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000A,SP
        JMP       (A0)
