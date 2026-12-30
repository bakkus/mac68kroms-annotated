; SYSUTIL.s
; Parameter RAM, dates, and OS utilities
; $004DA8-$005032

ReadParam:
        LEA       SPValid,A1
        BSR.S     READPARAM_CONT
        MOVEQ     #0,D0
        RTS
READPARAM_CONT:
        MOVEQ     #19,D2
READPARAM_LOOP:
        LSR.L     #$1,D0
        BCC.S     READPARAM_SKIP
        MOVE.B    (A1),(A0)+
READPARAM_SKIP:
        ADDQ.L    #1,A1
        DBF       D2,READPARAM_LOOP
        RTS
WriteParam:
        LEA       SPValid,A1
        EXG       A0,A1
        BSR.S     READPARAM_CONT
        BSR.W     WPOFF_CONT
        LEA       Scratch20,A1
        BSR.W     ReadPRAM
        LEA       SPValid,A0
        MOVEQ     #-87,D0
        MOVEQ     #4,D2
WRITEPARAM_LOOP:
        CMPM.L    (A0)+,(A1)+
        BNE.S     WRITEPARAM_ERR
        DBF       D2,WRITEPARAM_LOOP
        MOVEQ     #0,D0
WRITEPARAM_ERR:
        RTS
ReadDateTime:
        BSR.W     INITUTIL_CONT
        MOVE.L    Time,(A0)
        RTS
SetDateTime:
        MOVE.L    D0,Time
        BRA.W     INITUTIL_CONT_2
Delay:
        MOVE.W    #$2000,SR
        MOVE.L    Ticks,D0
        ADD.L     A0,D0
DELAY_LOOP:
        CMP.L     Ticks,D0
        BGT.S     DELAY_LOOP
        RTS
CmpString:
        MOVE.L    D3,-(SP)
        MOVE.W    D0,D2
        SWAP      D0
UPRSTRING_XLATE_BASE:
        CMP.W     D0,D2
        BNE.S     CMPSTRING_NEQ
        MOVEQ     #0,D2
        BRA.S     CMPSTRING_NEXT
CMPSTRING_LOOP:
        MOVE.B    (A1)+,D2
        BSR.S     STRING_XLATE
        MOVE.B    D2,D3
        MOVE.B    (A0)+,D2
        BSR.S     STRING_XLATE
        CMP.B     D2,D3
        BNE.S     CMPSTRING_NEQ
CMPSTRING_NEXT:
        DBF       D0,CMPSTRING_LOOP
        MOVEQ     #0,D0
        BRA.S     CMPSTRING_EXIT
CMPSTRING_NEQ:
        MOVEQ     #1,D0
CMPSTRING_EXIT:
        MOVE.L    (SP)+,D3
        RTS
STRING_XLATE:
        BTST.B    #9,D1
        BEQ.S     STRING_XLATE_LOWER
        CMPI.B    #$80,D2
        BCS.S     STRING_XLATE_LOWER
        CMPI.B    #$CD,D2
        BHI.S     STRING_XLATE_LOWER
        MOVE.B    UPRSTRING_XLATE_BASE(PC,D2.W),D2
STRING_XLATE_LOWER:
        BTST.B    #$0A,D1
        BNE.S     STRING_XLATE_DONE
        CMPI.B    #$61,D2
        BCS.S     STRING_XLATE_DONE
        CMPI.B    #$9F,D2
        BHI.S     STRING_XLATE_AC
        MOVE.B    STRING_XLATE_DONE+1(PC,D2.W),D2
        BRA.S     STRING_XLATE_DONE
STRING_XLATE_AC:
        CMPI.B    #$BE,D2
        BCS.S     STRING_XLATE_DONE
        CMPI.B    #$BF,D2
        BHI.S     STRING_XLATE_AE
        SUBI.B    #$10,D2
        BRA.S     STRING_XLATE_DONE
STRING_XLATE_AE:
        CMPI.B    #$CF,D2
        BNE.S     STRING_XLATE_DONE
        SUBQ.B    #1,D2
STRING_XLATE_DONE:
        RTS
UprString:
FontDispatch:
        MOVEQ     #0,D2
        BRA.S     UPRSTRING_LOOP_2
UPRSTRING_LOOP:
        MOVE.B    (A0),D2
        BSR.S     STRING_XLATE
        MOVE.B    D2,(A0)+
UPRSTRING_LOOP_2:
        DBF       D0,UPRSTRING_LOOP
        MOVEQ     #0,D0
        RTS
UPRSTRING_TBL:
        DC.B      'AACENOUaaaaaaceeeeiiiinooooouuuu'
        DC.W      $A0A1,$A2A3,$A4A5,$A6A7,$A8A9,$AAAB,$ACAD,$AE4F
        DC.W      $B0B1,$B2B3,$B4B5,$B6B7,$B8B9,$BA61,$6FBD,$BE6F
        DC.W      $C0C1,$C2C3,$C4C5,$C6C7,$C8C9,$CA41
        DC.B      'AOABCDEFGHIJKLMNOPQRSTUVWXYZ{|}~'
        DC.W      $7F80,$8182,$8384,$8586,$87CB,$8980,$CC81,$8283
        DC.W      $8F90,$9192,$9394,$9584,$9798,$9985,$CD9C,$9D9E
        DC.W      $8600
ReadPRAM:
        MOVEM.L   D1-D2/D5/A1,-(SP)
        MOVEQ     #-63,D1
        MOVEQ     #15,D5
        BSR.S     READPRAM_LOOP
        MOVEQ     #-95,D1
        MOVEQ     #3,D5
        BSR.S     READPRAM_LOOP
        MOVEM.L   (SP)+,D1-D2/D5/A1
        RTS
READPRAM_LOOP:
        BSR.W     ClkRW
        MOVE.B    D2,(A1)+
        ADDQ.B    #4,D1
        DBF       D5,READPRAM_LOOP
        RTS
READPRAM_CONT:
        DC.W      $A800,$0000,$CC0A,$CC0A,$0000,$0000,$0002,$6300
        DC.W      $0388,$004C
InitUtil:
        MOVEQ     #0,D0
        BSR.W     WPOff
        MOVEQ     #49,D1
        CLR.B     D2
        BSR.W     ClkRW
        BSR.W     WPOn
        LEA       SPValid,A1
        BSR.S     ReadPRAM
        BSR.S     INITUTIL_CONT
        MOVEQ     #0,D0
        CMPI.B    #$A8,(A1)
        BEQ.S     INITUTIL_OK
        MOVEQ     #-88,D0
        MOVEQ     #4,D1
        LEA       READPRAM_CONT(PC),A0
INITUTIL_LOOP:
        MOVE.L    (A0)+,(A1)+
        DBF       D1,INITUTIL_LOOP
        BSR.S     WPOFF_CONT
INITUTIL_OK:
        RTS
INITUTIL_CONT:
        MOVEM.L   D1-D2/D4-D5/A2-A3,-(SP)
        MOVEQ     #1,D4
        MOVEQ     #0,D0
INITUTIL_LOOP_2:
        MOVEQ     #-99,D1
        MOVEQ     #7,D5
        LEA       Scratch20,A2
        MOVEA.L   A2,A3
INITUTIL_LOOP_3:
        BSR.W     ClkRW
        MOVE.B    D2,(A2)+
        SUBQ.B    #4,D1
        DBF       D5,INITUTIL_LOOP_3
        CMPM.L    (A3)+,(A3)+
        BEQ.S     INITUTIL_FOUND
        DBF       D4,INITUTIL_LOOP_2
        MOVEQ     #-85,D0
INITUTIL_FOUND:
        MOVE.L    Scratch20,Time
        MOVEM.L   (SP)+,D1-D2/D4-D5/A2-A3
        TST.W     D0
        RTS
INITUTIL_CONT_2:
        MOVEM.L   D1-D5,-(SP)
        BSR.S     WPOff
        MOVE.L    Time,D3
        MOVEQ     #1,D5
INITUTIL_LOOP_4:
        MOVE.L    D3,D2
        MOVEQ     #1,D1
        MOVEQ     #3,D4
INITUTIL_LOOP_5:
        BSR.S     ClkRW
        ADDQ.B    #4,D1
        LSR.L     #$8,D2
        DBF       D4,INITUTIL_LOOP_5
        BSR.S     INITUTIL_CONT
        BNE.S     INITUTIL_ERR_2
        CMP.L     Time,D3
        BEQ.S     INITUTIL_ERR_2
        DBF       D5,INITUTIL_LOOP_4
        MOVEQ     #-86,D0
INITUTIL_ERR_2:
        BSR.S     WPOn
        MOVEM.L   (SP)+,D1-D5
        RTS
WPOn:
        MOVEQ     #53,D1
        MOVEQ     #-43,D2
        BRA.S     ClkRW
WPOff:
        MOVEQ     #53,D1
        MOVEQ     #85,D2
        BRA.S     ClkRW
WPOFF_CONT:
        MOVEM.L   D1-D3/A2,-(SP)
        BSR.S     WPOff
        LEA       SPValid,A2
        MOVE.B    #$41,D1
        MOVEQ     #15,D3
        BSR.S     WPOFF_LOOP
        MOVE.B    #$21,D1
        MOVEQ     #3,D3
        BSR.S     WPOFF_LOOP
        BSR.S     WPOn
        MOVEM.L   (SP)+,D1-D3/A2
        RTS
WPOFF_LOOP:
        MOVE.B    (A2)+,D2
        BSR.S     ClkRW
        ADDQ.B    #4,D1
        DBF       D3,WPOFF_LOOP
        RTS
