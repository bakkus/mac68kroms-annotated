; StdBits.s
; CopyBits
; $009A1E-$009E2C

StdBits:
        LINK.W    A6,#-$116
        MOVEM.L   D3-D7/A2-A4,-(SP)
        JSR       CheckPic(PC)
        BLE.W     STDBITS_NOTPIC
        MOVEA.L   $16(A6),A0
        LEA       -$E(A6),A1
        MOVEA.L   (A0),A3
        MOVE.W    4(A0),D4
        MOVE.L    6(A0),6(A1)
        MOVE.L    $A(A0),$A(A1)
        MOVEA.L   $12(A6),A0
        MOVE.W    (A0),D0
        SUB.W     6(A1),D0
        BLE.S     NXTHOR_CONT_3
        ADD.W     D0,6(A1)
        MULU.W    D4,D0
        ADDA.L    D0,A3
NXTHOR_CONT_3:
        MOVE.W    4(A0),D0
        CMP.W     $A(A1),D0
        BGE.S     BOTOK
        MOVE.W    D0,$A(A1)
BOTOK:
        MOVE.W    2(A0),D0
        SUB.W     8(A1),D0
        BLE.S     LEFTOK
        LSR.W     #3,D0
        ADDA.W    D0,A3
        LSL.W     #3,D0
        ADD.W     D0,8(A1)
LEFTOK:
        MOVE.W    6(A0),D0
        SUB.W     8(A1),D0
        ADDQ.W    #7,D0
        LSR.W     #3,D0
        LSL.W     #3,D0
        ADD.W     8(A1),D0
        CMP.W     $C(A1),D0
        BGE.S     LEFTOK_NORECT
        MOVE.W    D0,$C(A1)
LEFTOK_NORECT:
        MOVE.W    $C(A1),D5
        SUB.W     8(A1),D5
        ADDI.W    #$000F,D5
        LSR.W     #4,D5
        BLE.W     NOPACK_EXIT
        ADD.W     D5,D5
        MOVE.W    D5,4(A1)
        MOVE.B    #$90,-(SP)
        TST.L     8(A6)
        BEQ.S     LEFTOK_NORECT_NOPIC
        MOVE.B    #$90,(SP)
LEFTOK_NORECT_NOPIC:
        CMPI.W    #8,D5
        BLT.S     NOPACK
        ADDQ.B    #8,(SP)
NOPACK:
        JSR       PutPicByte(PC)
        PEA       -$A(A6)
        MOVE.W    #$000A,-(SP)
        JSR       PutPicData(PC)
        MOVE.L    $12(A6),-(SP)
        MOVE.W    #8,-(SP)
        JSR       PutPicData(PC)
        MOVE.L    $E(A6),-(SP)
        MOVE.W    #8,-(SP)
        JSR       PutPicData(PC)
        MOVE.W    $C(A6),-(SP)
        JSR       PutPicWord(PC)
        TST.L     8(A6)
        BEQ.S     NOPACK_SETUP
        MOVE.L    8(A6),-(SP)
        JSR       PutPicRgn(PC)
NOPACK_SETUP:
        LEA       -$E(A6),A2
        MOVE.W    $A(A2),D7
        SUB.W     6(A2),D7
        CMPI.W    #8,D5
        BLT.S     STDBITS_RAWROW_TEST
        BRA.S     STDBITS_PACKROW_TEST
NOPACK_PACK_LOOP:
        MOVE.L    A3,-$112(A6)
        LEA       -$10E(A6),A0
        MOVE.L    A0,-$116(A6)
        PEA       -$112(A6)
        PEA       -$116(A6)
        MOVE.W    D5,-(SP)
        JSR       PackBits(PC)
        MOVE.L    -$116(A6),D6
        LEA       -$10E(A6),A0
        SUB.L     A0,D6
        MOVE.B    D6,-(SP)
        JSR       PutPicByte(PC)
        PEA       -$10E(A6)
        MOVE.W    D6,-(SP)
        JSR       PutPicData(PC)
        ADDA.W    D4,A3
STDBITS_PACKROW_TEST:
        DBF       D7,NOPACK_PACK_LOOP
        BRA.S     NOPACK_EXIT
NOPACK_NOPACK_LOOP:
        MOVE.L    A3,-(SP)
        MOVE.W    D5,-(SP)
        JSR       PutPicData(PC)
        ADDA.W    D4,A3
STDBITS_RAWROW_TEST:
        DBF       D7,NOPACK_NOPACK_LOOP
NOPACK_EXIT:
        MOVEA.L   (A4),A3
STDBITS_NOTPIC:
        TST.W     $42(A3)
        BLT.S     STDBITS_NOTPIC_EXIT
        MOVE.L    $16(A6),-(SP)
        PEA       2(A3)
        MOVE.L    $12(A6),-(SP)
        MOVE.L    $E(A6),-(SP)
        MOVE.W    $C(A6),-(SP)
        MOVE.L    $1C(A3),-(SP)
        MOVE.L    $18(A3),-(SP)
        MOVE.L    8(A6),-(SP)
        BNE.S     STDBITS_NOTPIC_EMPTY
        MOVE.L    -$82(A4),(SP)
STDBITS_NOTPIC_EMPTY:
        JSR       StretchBits(PC)
STDBITS_NOTPIC_EXIT:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$0012,SP
        JMP       (A0)
CopyBits:
        LINK.W    A6,#0
        MOVEM.L   D6-D7/A2-A4,-(SP)
        MOVEA.L   (A5),A4
        MOVEA.L   (A4),A3
        MOVEA.L   $1A(A6),A2
        MOVE.L    (A2),D7
        MOVE.L    -$7A(A4),D6
        CMP.L     D6,D7
        BNE.S     STDBITS_NOTPIC_NO
        MOVE.L    $12(A6),-(SP)
        MOVE.L    6(A2),-(SP)
        JSR       ShieldCursor(PC)
STDBITS_NOTPIC_NO:
        MOVEA.L   $16(A6),A1
        MOVE.L    2(A3),D0
        CMP.L     (A1),D0
        BNE.S     NOTPORT
        MOVE.L    8(A3),D0
        CMP.L     6(A1),D0
        BEQ.S     CallBits
NOTPORT:
        MOVE.L    A2,-(SP)
        MOVE.L    A1,-(SP)
        MOVE.L    $12(A6),-(SP)
        MOVE.L    $E(A6),-(SP)
        MOVE.W    $C(A6),-(SP)
        MOVE.L    -$82(A4),-(SP)
        MOVE.L    (SP),-(SP)
        MOVE.L    8(A6),-(SP)
        BNE.S     NOTPORT_EMPTY
        MOVE.L    -$82(A4),(SP)
NOTPORT_EMPTY:
        JSR       StretchBits(PC)
        BRA.S     CALLBITS_RETURN
CallBits:
        MOVE.L    A2,-(SP)
        MOVE.L    $12(A6),-(SP)
        MOVE.L    $E(A6),-(SP)
        MOVE.W    $C(A6),-(SP)
        MOVE.L    8(A6),-(SP)
        MOVE.L    $68(A3),D0
        LEA       StdBits(PC),A0
        BEQ.S     CALLBITS_USESTD
        MOVEA.L   D0,A0
        MOVEA.L   $20(A0),A0
CALLBITS_USESTD:
        JSR       (A0)
CALLBITS_RETURN:
        CMP.L     D6,D7
        BNE.S     NOTPORT_NO
        JSR       ShowCursor(PC)
NOTPORT_NO:
        MOVEM.L   (SP)+,D6-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$0016,SP
        JMP       (A0)
ScrollRect:
        LINK.W    A6,#-8
        MOVEM.L   D6-D7/A3-A4,-(SP)
        MOVEA.L   (A5),A4
        MOVEA.L   (A4),A3
        TST.W     $42(A3)
        BLT.W     NOTPORT_EXIT
        TST.L     $C(A6)
        BEQ.W     NOTPORT_EXIT
        CLR.L     -(SP)
        JSR       NewRgn(PC)
        MOVE.L    (SP)+,D7
        CLR.L     -(SP)
        JSR       NewRgn(PC)
        MOVE.L    (SP)+,D6
        MOVE.L    D7,-(SP)
        MOVE.L    $10(A6),-(SP)
        JSR       RectRgn(PC)
        MOVE.L    D7,-(SP)
        MOVE.L    $18(A3),-(SP)
        MOVE.L    D7,-(SP)
        JSR       SectRgn(PC)
        MOVE.L    D7,-(SP)
        MOVE.L    $1C(A3),-(SP)
        MOVE.L    D7,-(SP)
        JSR       SectRgn(PC)
        MOVE.L    D7,-(SP)
        MOVE.L    D6,-(SP)
        JSR       CopyRgn(PC)
        MOVE.L    D6,-(SP)
        MOVE.L    $C(A6),-(SP)
        JSR       OfsetRgn(PC)
        MOVEA.L   $10(A6),A0
        MOVE.L    (A0)+,-8(A6)
        MOVE.L    (A0)+,-4(A6)
        MOVE.L    $C(A6),D0
        SUB.W     D0,-6(A6)
        SUB.W     D0,-2(A6)
        SWAP      D0
        SUB.W     D0,-8(A6)
        SUB.W     D0,-4(A6)
        MOVE.L    D7,-(SP)
        MOVE.L    D6,-(SP)
        MOVE.L    8(A6),-(SP)
        JSR       DiffRgn(PC)
        MOVE.L    $10(A6),-(SP)
        MOVE.L    8(A3),-(SP)
        JSR       ShieldCursor(PC)
        PEA       2(A3)
        MOVE.L    (SP),-(SP)
        PEA       -8(A6)
        MOVE.L    $10(A6),-(SP)
        CLR.W     -(SP)
        CLR.L     -(SP)
        MOVE.L    D6,-(SP)
        MOVE.L    D7,-(SP)
        MOVE.L    -$82(A4),-(SP)
        JSR       RgnBlt(PC)
        PEA       2(A3)
        MOVE.L    (SP),-(SP)
        MOVE.L    $10(A6),-(SP)
        MOVE.L    (SP),-(SP)
        MOVE.W    #8,-(SP)
        PEA       $20(A3)
        MOVE.L    8(A6),-(SP)
        MOVE.L    -$82(A4),-(SP)
        MOVE.L    (SP),-(SP)
        JSR       RgnBlt(PC)
        JSR       ShowCursor(PC)
        MOVE.L    D7,-(SP)
        JSR       DisposRgn(PC)
        MOVE.L    D6,-(SP)
        JSR       DisposRgn(PC)
        BRA.S     SCROLLRECT_EXIT
NOTPORT_EXIT:
        MOVE.L    8(A6),-(SP)
        JSR       SetEmptyRgn(PC)
SCROLLRECT_EXIT:
        MOVEM.L   (SP)+,D6-D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000C,SP
        JMP       (A0)
PackBits:
        LINK.W    A6,#0
        MOVE.L    A2,-(SP)
        MOVEA.L   $E(A6),A0
        MOVEA.L   (A0),A0
        MOVEA.L   $A(A6),A1
        MOVEA.L   (A1),A1
        MOVE.W    8(A6),D1
        SUBQ.W    #1,D1
        BLT.S     ENDFILL_EXIT
        MOVE.B    (A0)+,D0
        BRA.S     START
FILLOP:
        MOVE.B    -1(A0),D0
        SUB.W     A0,D2
        ADDQ.W    #1,D2
        MOVE.B    D2,(A2)
START:
        MOVE.W    A0,D2
        MOVEA.L   A1,A2
        CLR.B     (A1)+
        CMP.B     (A0),D0
        BNE.S     START_LOOP
        CMP.B     1(A0),D0
        BNE.S     START_LOOP
        BRA.S     COPYOP_LOOP
START_LOOP_READ:
        MOVE.B    (A0)+,D0
        CMP.B     (A0),D0
        BNE.S     START_LOOP
        CMP.B     1(A0),D0
        BEQ.S     COPYOP
START_LOOP:
        MOVE.B    D0,(A1)+
        DBF       D1,START_LOOP_READ
        SUB.W     A0,D2
        NEG.W     D2
        MOVE.B    D2,(A2)
        BRA.S     ENDFILL_EXIT
COPYOP:
        TST.W     D1
        BEQ.S     START_LOOP
        SUB.W     A0,D2
        NOT.W     D2
        MOVE.B    D2,(A2)
        MOVE.L    A0,D2
        MOVEA.L   A1,A2
        CLR.B     (A1)+
COPYOP_LOOP:
        MOVE.B    D0,(A1)+
NXTFILL:
        CMP.B     (A0)+,D0
        DBNE      D1,NXTFILL
        BEQ.S     NXTFILL_CONT
        SUBQ.W    #1,D1
        BGE.S     FILLOP
NXTFILL_CONT:
        SUB.W     A0,D2
        ADDQ.W    #1,D2
        MOVE.B    D2,(A2)
ENDFILL_EXIT:
        CLR.L     D0
        MOVE.W    8(A6),D0
        MOVEA.L   $E(A6),A0
        ADD.L     D0,(A0)
        MOVEA.L   $A(A6),A2
        MOVE.L    A1,(A2)
        MOVEA.L   (SP)+,A2
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000A,SP
        JMP       (A0)
UnpackBits:
        LINK.W    A6,#0
        MOVEA.L   $E(A6),A0
        MOVEA.L   (A0),A0
        MOVEA.L   $A(A6),A1
        MOVEA.L   (A1),A1
        MOVE.W    8(A6),D2
        EXT.L     D2
        ADD.L     A1,D2
        BRA.S     UNPACKBITS_SKIP
UNPACKBITS_CONT:
        EXT.W     D1
UNPACKBITS_LOOP:
        MOVE.B    (A0)+,(A1)+
        DBF       D1,UNPACKBITS_LOOP
UNPACKBITS_SKIP:
        CMPA.L    D2,A1
        BCC.W     UNPACKBITS_DONE
        MOVE.B    (A0)+,D1
        BPL.S     UNPACKBITS_CONT
        NEG.B     D1
        BVS.S     UNPACKBITS_SKIP
        EXT.W     D1
        MOVE.B    (A0)+,D0
UNPACKBITS_LOOP_2:
        MOVE.B    D0,(A1)+
        DBF       D1,UNPACKBITS_LOOP_2
        BRA.S     UNPACKBITS_SKIP
UNPACKBITS_DONE:
        MOVE.L    A0,D0
        MOVEA.L   $E(A6),A0
        MOVE.L    D0,(A0)
        MOVEA.L   $A(A6),A0
        MOVE.L    A1,(A0)
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000A,SP
        JMP       (A0)
