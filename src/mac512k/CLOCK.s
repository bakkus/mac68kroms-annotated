; CLOCK.s
; Real-time clock chip
; $005032-$00509A

ClkRW:
        MOVE.W    SR,-(SP)
        MOVEM.L   D1/D3-D5/A1,-(SP)
        MOVEA.L   #$EFE1FE,A1
        ORI.W     #$0300,SR
        MOVE.B    (A1),D3
        MOVEQ     #1,D4
        ANDI.B    #$F9,D3
        TST.B     D1
        BMI.S     CLKRW_READ
        BSR.S     WRITE_RTC_BYTE
        MOVE.W    D2,D1
        BSR.S     WRITE_RTC_BYTE
        BRA.S     CLKRW_EXIT
CLKRW_READ:
        BSR.S     WRITE_RTC_BYTE
        BSR.S     READ_RTC_BYTE
CLKRW_EXIT:
        BSET.B    #2,(A1)
        MOVEM.L   (SP)+,D1/D3-D5/A1
        RTE
WRITE_RTC_BYTE:
        MOVEQ     #7,D5
WRITE_RTC_BIT_LOOP:
        ROR.B     #1,D3
        ROXL.B    #1,D1
        ROXL.B    #1,D3
        MOVE.B    D3,(A1)
        BSET.B    D4,(A1)
        DBF       D5,WRITE_RTC_BIT_LOOP
        RTS
READ_RTC_BYTE:
        MOVEQ     #7,D5
        BCLR.B    #0,$400(A1)
        MOVE.B    D3,D4
        BSET.B    #1,D4
READ_RTC_BIT_LOOP:
        MOVE.B    D3,(A1)
        MOVE.B    D4,(A1)
        MOVE.B    (A1),D1
        LSR.B     #1,D1
        ROXL.B    #1,D2
        DBF       D5,READ_RTC_BIT_LOOP
        BSET.B    #0,$400(A1)
        RTS
