; QDUtil.s
; QuickDraw bit ops, shields, and small utilities
; $0053B4-$005776

BitAnd:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D0
        AND.L     (SP)+,D0
        MOVE.L    D0,(SP)
        JMP       (A0)
BitXor:
BitXOr:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D0
        MOVE.L    (SP)+,D1
        EOR.L     D1,D0
        MOVE.L    D0,(SP)
        JMP       (A0)
BitNot:
        MOVEA.L   (SP)+,A0
        NOT.L     (SP)
        MOVE.L    (SP)+,(SP)
        JMP       (A0)
BitOr:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D0
        OR.L      (SP)+,D0
        MOVE.L    D0,(SP)
        JMP       (A0)
BitShift:
        MOVEA.L   (SP)+,A0
        MOVE.W    (SP)+,D1
        BPL.S     SHLEFT
        NEG.W     D1
        MOVE.L    (SP)+,D0
        LSR.L     D1,D0
        BRA.S     BITSHIFT_DONE
SHLEFT:
        MOVE.L    (SP)+,D0
        LSL.L     D1,D0
BITSHIFT_DONE:
        MOVE.L    D0,(SP)
        JMP       (A0)
BitTst:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D1
        MOVE.W    D1,D0
        ASR.L     #$3,D1
        NOT.W     D0
        MOVEA.L   (SP)+,A1
        BTST.L    D0,0(A1,D1.L)
        SNE.B     (SP)
        NEG.B     (SP)
        JMP       (A0)
BitSet:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D1
        MOVE.W    D1,D0
        ASR.L     #$3,D1
        NOT.W     D0
        MOVEA.L   (SP)+,A1
        BSET.B    D0,0(A1,D1.L)
        JMP       (A0)
BitClr:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D1
        MOVE.W    D1,D0
        ASR.L     #$3,D1
        NOT.W     D0
        MOVEA.L   (SP)+,A1
        BCLR.B    D0,0(A1,D1.L)
        JMP       (A0)
Random:
        MOVEA.L   (A5),A0
        MOVE.W    #$41A7,D0
        MULU.W    -$7C(A0),D0
        MOVE.L    D0,D1
        CLR.W     D1
        SWAP      D1
        MOVE.W    #$41A7,D2
        MULU.W    -$7E(A0),D2
        ADD.L     D1,D2
        MOVE.L    D2,D1
        ADD.L     D1,D1
        CLR.W     D1
        SWAP      D1
        ANDI.L    #$FFFF,D0
        SUBI.L    #$7FFFFFFF,D0
        ANDI.L    #$7FFF,D2
        SWAP      D2
        ADD.L     D1,D2
        ADD.L     D2,D0
        BPL.S     RANDOM_UPDATE
        ADDI.L    #$7FFFFFFF,D0
RANDOM_UPDATE:
        MOVE.L    D0,-$7E(A0)
        CMPI.W    #$8000,D0
        BNE.S     RANDOM_UPDATE_NO
        CLR.W     D0
RANDOM_UPDATE_NO:
        MOVE.W    D0,4(SP)
        RTS
ForeColor:
        MOVEQ     #80,D0
        JMP       L_mPortLong(PC)
BackColor:
        MOVEQ     #84,D0
        JMP       L_mPortLong(PC)
ColorBit:
        MOVEQ     #88,D0
        JMP       L_mPortWord(PC)
BitMask:
        ANDI.W    #$000F,D0
        ADD.W     D0,D0
        MOVE.W    MASKTAB(PC,D0.W),D0
        NOT.W     D0
        RTS
LeftMask:
        ANDI.W    #$000F,D0
        ADD.W     D0,D0
        MOVE.W    MASKTAB(PC,D0.W),D0
        RTS
LEFTMASK_CONT:
        ANDI.W    #$000F,D0
        ADD.W     D0,D0
        MOVE.W    L_0054D8(PC,D0.W),D0
        RTS
MASKTAB:
        DC.W      $0000,$8000,$C000,$E000,$F000,$F800,$FC00,$FE00
        DC.W      $FF00,$FF80,$FFC0,$FFE0,$FFF0,$FFF8,$FFFC,$FFFE
L_0054D8:
        DC.W      $8000,$4000,$2000,$1000,$0800,$0400,$0200,$0100
        DC.W      $0080,$0040,$0020,$0010,$0008,$0004,$0002,$0001
PatExpand:
        LINK.W    A6,#-$10
        MOVE.L    A4,-(SP)
        MOVEA.L   (A5),A4
        MOVEQ     #7,D0
        AND.W     -$A8(A4),D0
        BEQ.S     PATEXPAND_SKIP
        MOVE.L    (A0),-$10(A6)
        MOVE.L    4(A0),-$C(A6)
        MOVE.L    (A0),-8(A6)
        MOVE.L    4(A0),-4(A6)
        LEA       -$10(A6),A0
        ADDA.W    D0,A0
PATEXPAND_SKIP:
        ADD.W     -$A6(A4),D2
        ANDI.W    #7,D2
        MOVEQ     #7,D1
        MOVEA.L   (A4),A4
        MOVE.W    $5A(A4),D0
        CMPI.W    #2,D0
        BEQ.S     NORMAL_CONT
        CMPI.W    #$FFFE,D0
        BEQ.S     DLOOP_CONT
NORMAL:
        MOVE.B    (A0)+,D0
        EOR.B     D7,D0
        ROL.B     D2,D0
        MOVE.B    D0,(A1)+
        MOVE.B    D0,(A1)+
        MOVE.W    -2(A1),(A1)+
        MOVE.L    -4(A1),$1C(A1)
        DBF       D1,NORMAL
        BRA.S     PATEXPAND_DONE
NORMAL_CONT:
        CLR.W     D0
DLOOP:
        MOVE.B    (A0)+,D0
        EOR.B     D7,D0
        ROL.B     D2,D0
        MOVE.B    D0,-(SP)
        LSR.B     #4,D0
        MOVE.B    STRETCH(PC,D0.W),(A1)+
        MOVEQ     #15,D0
        AND.B     (SP)+,D0
        MOVE.B    STRETCH(PC,D0.W),(A1)+
        MOVE.W    -2(A1),(A1)+
        MOVE.L    -4(A1),(A1)+
        DBF       D1,DLOOP
        BRA.S     PATEXPAND_DONE
DLOOP_CONT:
        CLR.W     D0
THINLP:
        MOVE.B    (A0)+,D0
        EOR.B     D7,D0
        ROL.B     D2,D0
        MOVE.B    D0,-(SP)
        LSR.B     #4,D0
        MOVE.B    THINSTR(PC,D0.W),(A1)+
        MOVEQ     #15,D0
        AND.B     (SP)+,D0
        MOVE.B    THINSTR(PC,D0.W),(A1)+
        MOVE.W    -2(A1),(A1)+
        CLR.L     (A1)+
        DBF       D1,THINLP
PATEXPAND_DONE:
        MOVEA.L   (SP)+,A4
        UNLK      A6
        RTS
STRETCH:
        DC.W      $0003,$0C0F
        DC.B      '03<?'
        DC.W      $C0C3,$CCCF,$F0F3,$FCFF
THINSTR:
        DC.W      $0001,$0405,$1011,$1415
        DC.B      '@ADEPQTU'
ColorMap:
        MOVEM.L   D0-D3/A0,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.W    $58(A0),D2
        MOVE.W    $1C(SP),D3
        MOVEQ     #3,D0
        AND.W     D3,D0
        BEQ.S     COLORMAP_COPY
        CMPI.W    #2,D0
        BEQ.S     COLOROK
        BGT.S     BICMODE
        MOVE.L    $50(A0),D1
COLORMAP_SHARE:
        BTST.L    D2,D1
        BNE.S     COLOROK
        EORI.W    #2,D3
        BRA.S     NEWMODE
BICMODE:
        MOVE.L    $54(A0),D1
        NOT.L     D1
        BRA.S     COLORMAP_SHARE
COLORMAP_COPY:
        MOVE.L    $50(A0),D0
        MOVE.L    $54(A0),D1
        BTST.L    D2,D0
        BEQ.S     FORE0
        BTST.L    D2,D1
        BEQ.S     COLOROK
        MOVE.W    #8,D3
USEPAT:
        MOVEA.L   (A5),A0
        LEA       -$10(A0),A0
        MOVE.L    A0,$18(SP)
        BRA.S     NEWMODE
FORE0:
        BTST.L    D2,D1
        BNE.S     INVMODE
        MOVE.W    #$000C,D3
        BRA.S     USEPAT
INVMODE:
        EORI.W    #4,D3
NEWMODE:
        MOVE.W    D3,$1C(SP)
COLOROK:
        MOVEM.L   (SP)+,D0-D3/A0
        RTS
L_mPortWord:
        MOVEA.L   (SP)+,A1
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.W    (SP)+,0(A0,D0.W)
        JMP       (A1)
L_mPortLong:
        MOVEA.L   (SP)+,A1
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.L    (SP)+,0(A0,D0.W)
        JMP       (A1)
GetPixel:
        JSR       HideCursor(PC)
        MOVE.L    (SP)+,D2
        MOVEA.L   (A5),A1
        MOVEA.L   (A1),A1
        MOVE.W    (SP)+,D0
        SUB.W     8(A1),D0
        MOVE.W    (SP)+,D1
        SUB.W     $A(A1),D1
        MULU.W    6(A1),D0
        MOVEA.L   2(A1),A1
        ADDA.L    D0,A1
        MOVE.W    D1,D0
        NOT.W     D0
        LSR.W     #3,D1
        BTST.L    D0,0(A1,D1.W)
        SNE.B     (SP)
        NEG.B     (SP)
        MOVE.L    D2,-(SP)
        JMP       ShowCursor(PC)
        MOVEA.L   4(SP),A0
        MOVE.L    (SP)+,(SP)
        JMP       (A0)
StuffHex:
        MOVEA.L   4(SP),A0
        MOVEA.L   8(SP),A1
        MOVE.L    (SP),8(SP)
        ADDQ.W    #8,SP
        MOVE.B    (A0)+,D2
        ANDI.W    #$00FE,D2
        BEQ.S     ENDHEX
HEXLOOP:
        BSR.S     NEXTHEX
        MOVE.B    D0,D1
        BSR.S     NEXTHEX
        LSL.B     #4,D1
        ADD.B     D0,D1
        MOVE.B    D1,(A1)+
        SUBQ.W    #2,D2
        BNE.S     HEXLOOP
ENDHEX:
        RTS
NEXTHEX:
        MOVE.B    (A0)+,D0
        CMPI.B    #$39,D0
        BLE.S     SMALL
        ADDI.B    #9,D0
SMALL:
        ANDI.B    #$0F,D0
        RTS
DrawSlab:
        CMP.W     D2,D1
        BGE.S     DONESLAB
        CMP.W     6(A3),D1
        BGE.S     DONESLAB
        CMP.W     2(A3),D1
        BGE.S     DRAWSLAB_RIGHTCLIP
        MOVE.W    2(A3),D1
DRAWSLAB_RIGHTCLIP:
        CMP.W     2(A3),D2
        BLE.S     DONESLAB
        CMP.W     6(A3),D2
        BLE.S     DRAWSLAB_BODY
        MOVE.W    6(A3),D2
DRAWSLAB_BODY:
        MOVE.W    D2,D0
        JSR       LeftMask(PC)
        MOVE.W    D0,D3
        MOVE.W    D1,D0
        JSR       BitMask(PC)
        EXG       D0,D1
        ASR.W     #3,D0
        ANDI.W    #$FFFE,D0
        ADDA.W    D0,A1
        ADDA.W    D0,A2
        ASR.W     #3,D2
        ANDI.W    #$FFFE,D2
        SUB.W     D0,D2
        ASR.W     #1,D2
        JMP       (A0)
DONESLAB:
        RTS
SlabMode:
        ANDI.W    #3,D2
        ADD.W     D2,D2
        LEA       SLABMODE_TBL(PC),A0
        ADDA.W    0(A0,D2.W),A0
        RTS
SLABMODE_TBL:
        ORI.B     #$2E,(A4)+
        ORI.W     #$0054,D0
SLABMODE_HANDLERS:
        AND.W     D3,D1
SLAB_NEXT8:
        MOVE.W    D6,D0
        AND.W     (A2)+,D1
        AND.W     D1,D0
        NOT.W     D1
        AND.W     (A1),D1
        OR.W      D0,D1
        MOVE.W    D1,(A1)+
        MOVEQ     #-1,D1
        SUBQ.W    #1,D2
        BGT.S     SLAB_NEXT8
        BEQ.S     SLABMODE_HANDLERS
        RTS
SLAB_END9:
        AND.W     D3,D1
SLAB_NEXT9:
        AND.W     D6,D1
        AND.W     (A2)+,D1
        OR.W      D1,(A1)+
        MOVEQ     #-1,D1
        SUBQ.W    #1,D2
        BGT.S     SLAB_NEXT9
        BEQ.S     SLAB_END9
        RTS
SLAB_END10:
        AND.W     D3,D1
SLAB_NEXT10:
        AND.W     D6,D1
        AND.W     (A2)+,D1
        EOR.W     D1,(A1)+
        MOVEQ     #-1,D1
        SUBQ.W    #1,D2
        BGT.S     SLAB_NEXT10
        BEQ.S     SLAB_END10
        RTS
SLAB_END11:
        AND.W     D3,D1
SLAB_NEXT11:
        AND.W     D6,D1
        AND.W     (A2)+,D1
        NOT.W     D1
        AND.W     D1,(A1)+
        MOVEQ     #-1,D1
        SUBQ.W    #1,D2
        BGT.S     SLAB_NEXT11
        BEQ.S     SLAB_END11
        RTS
