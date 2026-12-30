; CritErr.s
; Sad Mac icon and the boot-time error screen
; $00078E-$000904

PUTICON_REBASE:
        ADDA.L    A3,A2
PutIcon:
        MOVEQ     #15,D3
        MOVEA.L   A2,A0
        MOVEQ     #3,D2
ICON_ROW_LOOP:
        MOVE.W    #$0100,D4
        MOVE.B    (A4)+,D4
ICON_BIT_LOOP:
        LSR.W     #1,D4
        BEQ.S     ICON_NEXT_ROW
        BCC.S     ICON_COPY_BYTE
        CLR.B     (A2)+
        BRA.S     ICON_BYTE_COUNT
ICON_COPY_BYTE:
        MOVE.B    (A4)+,(A2)+
ICON_BYTE_COUNT:
        DBF       D2,ICON_BIT_LOOP
        ADDA.W    #$003C,A2
        MOVEQ     #3,D2
        BRA.S     ICON_BIT_LOOP
ICON_NEXT_ROW:
        DBF       D3,ICON_ROW_LOOP
        MOVEA.L   A0,A1
        MOVEQ     #30,D3
ICON_XOR_PROPAGATE:
        ADDA.W    #$0040,A1
        MOVE.L    (A0),D4
        EOR.L     D4,(A1)
        MOVEA.L   A1,A0
        DBF       D3,ICON_XOR_PROPAGATE
        JMP       (A6)
ShowSadMac:
        LEA       DT_mSadMac(PC),A0
DRAW_MAC_ICON:
        LEA       ICON_MAC_OUTLINE(PC),A4
        MOVE.L    A0,D7
        MOVEA.L   #$7CB5E,A2
        LEA       DRAW_FACE_OVERLAY(PC),A6
        BRA.S     PUTICON_REBASE
DRAW_FACE_OVERLAY:
        MOVEA.L   #$7CCDF,A2
        MOVEA.L   D7,A4
        LEA       ICON_DRAW_RETURN(PC),A6
        BRA.W     PutSymbol
ICON_DRAW_RETURN:
        JMP       (A5)
ShowHappyMac:
        LEA       DT_mHappyMac(PC),A0
        BRA.S     DRAW_MAC_ICON
PutSymbol:
        ADDA.L    A3,A2
        MOVEQ     #9,D2
PUTSYMBOL_LOOP:
        MOVE.B    (A4)+,(A2)+
        MOVE.B    (A4)+,(A2)+
        ADDA.W    #$003E,A2
        DBF       D2,PUTSYMBOL_LOOP
PUTSYMBOL_EXIT:
        JMP       (A6)
ICON_MAC_OUTLINE:
        DC.W      $0057,$FFFF,$D5FF,$FFFF,$FF06,$F83F,$E1FF,$FF0F
        DC.W      $60E3,$FFFF,$8FE0,$0F66,$E00F,$E00F,$66E0,$0FE0
        DC.W      $0F66,$E00F,$E00F,$66E0,$0FE0,$0F66,$E00F,$E00F
        DC.W      $06E0,$0FE3,$FFFF,$8F60,$E1FF,$FF0F,$E00F,$66E0
        DC.W      $0FE0,$0F22,$E33F,$0FE3,$3F0F,$66E0,$0FE0,$0F06
        DC.W      $E00F,$FFFF,$FFFF,$60F7,$FFFF,$DFF0,$1F06,$F01F
        DC.W      $F7FF,$FFDF
ICON_DISK:
        DC.W      $007F,$FFFF,$F5FE,$FFFE,$FF33,$700F,$F807,$F703
        DC.W      $FFBB,$F870,$9801,$FFFF,$FFFE,$FF00,$07FF,$FFE0
        DC.W      $0FFF,$FFF0,$FFFF,$FFFF,$FFFF,$FF0F,$77FF,$FFEF
DT_mHappyMac:
        DC.W      $0000,$1110,$1110,$0100,$0100,$0300,$0000,$0840
        DC.W      $0780,$0000
DT_mSadMac:
        DC.W      $2828,$1010,$2828,$0000,$0480,$0300,$0000,$0FC0
        DC.W      $1030,$0008
DT_mQMark:
        DC.W      $0000,$0000,$07E0,$0FF0,$0C30,$0C30,$0070,$00E0
        DC.W      $01C0,$0180,$0180,$0000,$0180,$0180,$0000
DT_mXMark:
        DC.W      $0000,$0000,$1008,$381C,$1C38,$0E70,$07E0,$03C0
        DC.W      $03C0,$07E0,$0E70,$1C38,$381C,$1008,$0000
