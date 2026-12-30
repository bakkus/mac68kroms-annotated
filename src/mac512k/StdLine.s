; StdLine.s
; StdLine
; $006710-$0068FE

StdLine:
        LINK.W    A6,#0
        MOVEM.L   D5-D7/A3-A4,-(SP)
        JSR       CheckPic(PC)
        BLE.W     STDLINE_NOTPIC
        CLR.B     -(SP)
        JSR       PutPicVerb(PC)
        MOVEQ     #32,D7
        MOVEA.L   $5C(A3),A4
        MOVEA.L   (A4),A4
        MOVE.L    $30(A3),D0
        CMP.L     $2A(A4),D0
        BNE.S     STDLINE_NO
        ADDQ.W    #1,D7
STDLINE_NO:
        MOVE.W    $A(A6),D6
        SUB.W     D0,D6
        MOVE.W    D6,D0
        EXT.W     D0
        CMP.W     D6,D0
        BNE.S     PUTOP
        MOVE.W    8(A6),D5
        SUB.W     $30(A3),D5
        MOVE.W    D5,D0
        EXT.W     D0
        CMP.W     D5,D0
        BNE.S     PUTOP
        ADDQ.W    #2,D7
PUTOP:
        MOVE.B    D7,-(SP)
        JSR       PutPicByte(PC)
        BTST.B    #0,D7
        BNE.S     STDLINE_STARTOK
        MOVE.L    $30(A3),-(SP)
        JSR       PutPicLong(PC)
STDLINE_STARTOK:
        BTST.B    #1,D7
        BNE.S     DHDV
        MOVE.L    8(A6),-(SP)
        JSR       PutPicLong(PC)
        BRA.S     STDLINE_UPDATE
DHDV:
        MOVE.B    D6,-(SP)
        JSR       PutPicByte(PC)
        MOVE.B    D5,-(SP)
        JSR       PutPicByte(PC)
STDLINE_UPDATE:
        MOVEA.L   $5C(A3),A4
        MOVEA.L   (A4),A4
        MOVE.L    8(A6),$2A(A4)
STDLINE_NOTPIC:
        MOVE.L    8(A6),-(SP)
        JSR       DoLine(PC)
        MOVEM.L   (SP)+,D5-D7/A3-A4
        UNLK      A6
        MOVE.L    (SP)+,(SP)
        RTS
LineTo:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.L    $68(A0),D0
        LEA       StdLine(PC),A0
        BEQ.S     LINETO_USESTD
        MOVEA.L   D0,A0
        MOVEA.L   4(A0),A0
LINETO_USESTD:
        JMP       (A0)
Line:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.W    $32(A0),D0
        ADD.W     D0,6(SP)
        MOVE.W    $30(A0),D0
        ADD.W     D0,4(SP)
        JMP       LineTo(PC)
MoveTo:
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A5),A1
        MOVEA.L   (A1),A1
        MOVE.L    (SP)+,$30(A1)
        JMP       (A0)
Move:
        MOVEA.L   (SP)+,A0
        MOVE.W    (SP)+,D0
        MOVE.W    (SP)+,D1
        MOVEA.L   (A5),A1
        MOVEA.L   (A1),A1
        ADD.W     D0,$30(A1)
        ADD.W     D1,$32(A1)
        JMP       (A0)
DoLine:
        MOVEM.L   D6-D7/A3-A4,-(SP)
        MOVEA.L   (A5),A4
        MOVEA.L   (A4),A3
        MOVE.L    $14(SP),D7
        MOVE.L    $30(A3),D6
        TST.L     $64(A3)
        BEQ.S     NOTPOLY
        MOVEA.L   -$A2(A4),A1
        MOVEA.L   (A1),A0
        MOVE.W    (A0),D0
        CMPI.W    #$000A,D0
        BNE.S     DOLINE_CONT
        MOVE.L    D6,0(A0,D0.W)
        ADDQ.W    #4,D0
DOLINE_CONT:
        MOVE.L    D7,0(A0,D0.W)
        ADDQ.W    #4,D0
        MOVE.W    D0,(A0)
        CMP.W     -$A4(A4),D0
        BLT.S     SIZEOK
        ADDI.W    #$0100,-$A4(A4)
        MOVE.L    A1,-(SP)
        MOVE.W    -$A4(A4),-(SP)
        JSR       SetHSize(PC)
SIZEOK:
        BRA.S     DOLINE_NOTRGN
NOTPOLY:
        TST.L     $60(A3)
        BEQ.S     DOLINE_NOTRGN
        MOVE.L    D6,-(SP)
        MOVE.L    D7,-(SP)
        MOVE.L    -$94(A4),-(SP)
        PEA       -$96(A4)
        PEA       -$98(A4)
        JSR       PutLine(PC)
DOLINE_NOTRGN:
        MOVE.L    D6,-(SP)
        MOVE.L    D7,-(SP)
        JSR       DrawLine(PC)
        MOVE.L    D7,$30(A3)
        MOVEM.L   (SP)+,D6-D7/A3-A4
        MOVE.L    (SP)+,(SP)
        RTS
HidePen:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        SUBQ.W    #1,$42(A0)
        RTS
ShowPen:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        ADDQ.W    #1,$42(A0)
        RTS
GetPenState:
        MOVEQ     #1,D0
        BRA.S     SETPENSTATE_CONT
SetPenState:
        CLR.W     D0
SETPENSTATE_CONT:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        LEA       $30(A0),A0
        MOVEA.L   4(SP),A1
        TST.W     D0
        BNE.S     NOTSET
        EXG       A0,A1
NOTSET:
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.W    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (SP)+,(SP)
        RTS
GetPen:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVEA.L   4(SP),A1
        MOVE.L    $30(A0),(A1)
        MOVE.L    (SP)+,(SP)
        RTS
PenSize:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.L    4(SP),$34(A0)
        MOVE.L    (SP)+,(SP)
        RTS
PenMode:
        MOVEQ     #56,D0
        JMP       L_mPortWord(PC)
PenPat:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        LEA       $3A(A0),A0
        MOVEA.L   4(SP),A1
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (SP)+,(SP)
        RTS
PenNormal:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.L    #$10001,$34(A0)
        MOVE.W    #8,$38(A0)
        MOVEQ     #-1,D0
        MOVE.L    D0,$3A(A0)
        MOVE.L    D0,$3E(A0)
        RTS
