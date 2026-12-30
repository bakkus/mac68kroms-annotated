; InitGraf.s
; InitGraf, ports, points, and rectangles
; $005870-$005C06

InitGraf:
        LINK.W    A6,#0
        MOVE.L    A4,-(SP)
        MOVEA.L   8(A6),A4
        MOVE.L    A4,(A5)
        LEA       -$CA(A4),A0
        LEA       4(A4),A1
CLRLP:
        CLR.W     (A0)+
        CMPA.L    A1,A0
        BNE.S     CLRLP
        LEA       -$90(A4),A4
        MOVE.L    A4,D0
        MOVE.W    #$000A,(A4)+
        MOVE.L    #$80018001,(A4)+
        MOVE.L    #$7FFF7FFF,(A4)+
        MOVE.L    A4,D1
        MOVE.L    D0,(A4)+
        MOVE.L    D1,(A4)+
        MOVEQ     #1,D0
        MOVE.L    D0,(A4)+
        CLR.L     -(SP)
        JSR       PUSH_JScrnAddr(PC)
        MOVE.L    (SP)+,(A4)+
        PEA       8(A4)
        PEA       6(A4)
        JSR       PUSH_JScrnSize(PC)
        MOVE.W    8(A4),D0
        LSR.W     #3,D0
        MOVE.W    D0,(A4)+
        CLR.L     (A4)+
        ADDQ.W    #4,A4
        MOVEQ     #26,D0
        LEA       CURDATA(PC),A0
CRSRLP:
        MOVE.L    (A0)+,(A4)+
        DBF       D0,CRSRLP
        MOVEA.L   (SP)+,A4
        UNLK      A6
        MOVE.L    (SP)+,(SP)
        RTS
CURDATA:
        DC.W      $0000,$4000,$6000,$7000,$7800,$7C00,$7E00,$7F00
        DC.W      $7F80,$7C00,$6C00,$4600,$0600,$0300,$0300,$0000
CURMASK:
        DC.W      $C000,$E000,$F000,$F800,$FC00,$FE00,$FF00,$FF80
        DC.W      $FFC0,$FFE0,$FE00,$EF00,$CF00,$8780,$0780,$0380
CURHOTSPOT:
        DC.W      $0001,$0001
QDPATTERNS:
        DC.W      $77DD,$77DD,$77DD,$77DD,$8822,$8822,$8822,$8822
        DC.W      $AA55,$AA55,$AA55,$AA55,$FFFF,$FFFF,$FFFF,$FFFF
        DC.W      $0000,$0000,$0000,$0000
OpenPort:
        CLR.L     -(SP)
        JSR       NewRgn(PC)
        CLR.L     -(SP)
        JSR       NewRgn(PC)
        MOVEA.L   $C(SP),A0
        MOVE.L    (SP)+,$1C(A0)
        MOVE.L    (SP)+,$18(A0)
InitPort:
        MOVEA.L   (A5),A0
        MOVEA.L   4(SP),A1
        MOVE.L    A1,(A0)
        CLR.W     (A1)+
        LEA       -$7A(A0),A0
        MOVE.L    (A0)+,(A1)+
        MOVE.W    (A0)+,(A1)+
        MOVE.L    (A0),(A1)+
        MOVE.L    4(A0),(A1)+
        MOVE.L    (A0),(A1)+
        MOVE.L    4(A0),(A1)+
        MOVE.L    (A1)+,-(SP)
        MOVE.L    A0,-(SP)
        JSR       RectRgn(PC)
        MOVEA.L   4(SP),A1
        MOVEA.L   (A5),A0
        MOVE.L    -$82(A0),-(SP)
        MOVE.L    $1C(A1),-(SP)
        JSR       CopyRgn(PC)
        MOVEA.L   4(SP),A1
        LEA       $20(A1),A1
        CLR.L     (A1)+
        CLR.L     (A1)+
        MOVEQ     #-1,D0
        MOVE.L    D0,(A1)+
        MOVE.L    D0,(A1)+
        CLR.L     (A1)+
        MOVE.L    #$10001,(A1)+
        MOVE.W    #8,(A1)+
        MOVE.L    D0,(A1)+
        MOVE.L    D0,(A1)+
        CLR.W     (A1)+
        CLR.L     (A1)+
        MOVE.W    #1,(A1)+
        CLR.W     (A1)+
        CLR.L     (A1)+
        MOVE.L    #$21,(A1)+
        MOVE.L    #$1E,(A1)+
        CLR.L     (A1)+
        CLR.L     (A1)+
        CLR.L     (A1)+
        CLR.L     (A1)+
        CLR.L     (A1)+
        MOVE.L    (SP)+,(SP)
        RTS
ClosePort:
        MOVEA.L   4(SP),A0
        MOVE.L    $1C(A0),-(SP)
        JSR       DisposRgn(PC)
        MOVEA.L   4(SP),A0
        MOVE.L    $18(A0),-(SP)
        JSR       DisposRgn(PC)
        MOVE.L    (SP)+,(SP)
        RTS
SetStdProcs:
        MOVEA.L   4(SP),A1
        LEA       StdText(PC),A0
        MOVE.L    A0,(A1)+
        LEA       StdLine(PC),A0
        MOVE.L    A0,(A1)+
        LEA       StdRect(PC),A0
        MOVE.L    A0,(A1)+
        LEA       StdRRect(PC),A0
        MOVE.L    A0,(A1)+
        LEA       StdOval(PC),A0
        MOVE.L    A0,(A1)+
        LEA       StdArc(PC),A0
        MOVE.L    A0,(A1)+
        LEA       StdPoly(PC),A0
        MOVE.L    A0,(A1)+
        LEA       StdRgn(PC),A0
        MOVE.L    A0,(A1)+
        LEA       StdBits(PC),A0
        MOVE.L    A0,(A1)+
        LEA       StdComment(PC),A0
        MOVE.L    A0,(A1)+
        LEA       StdTxMeas(PC),A0
        MOVE.L    A0,(A1)+
        LEA       StdGetPic(PC),A0
        MOVE.L    A0,(A1)+
        LEA       StdPutPic(PC),A0
        MOVE.L    A0,(A1)+
        MOVE.L    (SP)+,(SP)
        RTS
LocalToGlobal:
        MOVEM.L   D0/A0-A1,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVEA.L   $10(SP),A1
        MOVE.W    8(A0),D0
        SUB.W     D0,(A1)+
        MOVE.W    $A(A0),D0
        SUB.W     D0,(A1)+
        MOVEM.L   (SP)+,D0/A0-A1
        MOVE.L    (SP)+,(SP)
        RTS
GlobalToLocal:
        MOVEM.L   D0/A0-A1,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVEA.L   $10(SP),A1
        MOVE.W    8(A0),D0
        ADD.W     D0,(A1)+
        MOVE.W    $A(A0),D0
        ADD.W     D0,(A1)+
        MOVEM.L   (SP)+,D0/A0-A1
        MOVE.L    (SP)+,(SP)
        RTS
GrafDevice:
        MOVEQ     #0,D0
        JMP       L_mPortWord(PC)
SetPort:
        MOVEA.L   (A5),A0
        MOVE.L    4(SP),(A0)
        MOVE.L    (SP)+,(SP)
        RTS
GetPort:
        MOVEA.L   (A5),A0
        MOVEA.L   4(SP),A1
        MOVE.L    (A0),(A1)
        MOVE.L    (SP)+,(SP)
        RTS
SetPBits:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        LEA       2(A0),A0
        MOVEA.L   4(SP),A1
        MOVE.L    (A1)+,(A0)+
        MOVE.W    (A1)+,(A0)+
SETPORTBITS_SHARE:
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (SP)+,(SP)
        RTS
PortSize:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.W    $12(A0),D0
        ADD.W     6(SP),D0
        MOVE.W    D0,$16(A0)
        MOVE.W    $10(A0),D0
        ADD.W     4(SP),D0
        MOVE.W    D0,$14(A0)
        MOVE.L    (SP)+,(SP)
        RTS
MovePortTo:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.W    $12(A0),D0
        SUB.W     $A(A0),D0
        SUB.W     6(SP),D0
        MOVE.W    $10(A0),D1
        SUB.W     8(A0),D1
        SUB.W     4(SP),D1
        ADD.W     D0,$A(A0)
        ADD.W     D0,$E(A0)
        ADD.W     D1,8(A0)
        ADD.W     D1,$C(A0)
        MOVE.L    (SP)+,(SP)
        RTS
SetOrigin:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.L    4(SP),D0
        CMP.L     $10(A0),D0
        BEQ.S     SETORIGIN_DONE
        MOVE.W    6(SP),D0
        SUB.W     $12(A0),D0
        MOVE.W    4(SP),D1
        SUB.W     $10(A0),D1
        ADD.W     D0,$A(A0)
        ADD.W     D0,$E(A0)
        ADD.W     D1,8(A0)
        ADD.W     D1,$C(A0)
        ADD.W     D0,$12(A0)
        ADD.W     D0,$16(A0)
        ADD.W     D1,$10(A0)
        ADD.W     D1,$14(A0)
        MOVE.L    $18(A0),-(SP)
        MOVE.W    D0,-(SP)
        MOVE.W    D1,-(SP)
        JSR       OfsetRgn(PC)
SETORIGIN_DONE:
        MOVE.L    (SP)+,(SP)
        RTS
SetClip:
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A5),A1
        MOVEA.L   (A1),A1
        MOVE.L    $1C(A1),-(SP)
        MOVE.L    A0,-(SP)
        JMP       CopyRgn(PC)
GetClip:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D0
        MOVEA.L   (A5),A1
        MOVEA.L   (A1),A1
        MOVE.L    $1C(A1),-(SP)
        MOVE.L    D0,-(SP)
        MOVE.L    A0,-(SP)
        JMP       CopyRgn(PC)
ClipRect:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVEA.L   4(SP),A1
        MOVE.L    $1C(A0),-(SP)
        MOVE.L    A1,-(SP)
        JSR       RectRgn(PC)
        MOVE.L    (SP)+,(SP)
        RTS
BackPat:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        LEA       $20(A0),A0
        MOVEA.L   4(SP),A1
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (SP)+,(SP)
        RTS
AddPt:
        MOVEM.L   D0/A0,-(SP)
        MOVEA.L   $C(SP),A0
        MOVE.W    $10(SP),D0
        ADD.W     D0,(A0)+
        MOVE.W    $12(SP),D0
        ADD.W     D0,(A0)+
        MOVEM.L   (SP)+,D0/A0
        MOVE.L    (SP)+,(SP)
        MOVE.L    (SP)+,(SP)
        RTS
SubPt:
        MOVEM.L   D0/A0,-(SP)
        MOVEA.L   $C(SP),A0
        MOVE.W    $10(SP),D0
        SUB.W     D0,(A0)+
        MOVE.W    $12(SP),D0
        SUB.W     D0,(A0)+
        MOVEM.L   (SP)+,D0/A0
        MOVE.L    (SP)+,(SP)
        MOVE.L    (SP)+,(SP)
        RTS
SetPt:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D0
        MOVEA.L   (SP)+,A1
        MOVE.L    D0,(A1)
        JMP       (A0)
EqualPt:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D0
        CMP.L     (SP)+,D0
        SEQ.B     (SP)
        NEG.B     (SP)
        JMP       (A0)
