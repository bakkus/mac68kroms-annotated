; MEMTEST.s
; ROM checksum and the RAM address-line test
; $00067A-$00078E

ChecksumRomAndTestMemory:
        MOVEQ     #0,D0
        MOVEQ     #0,D1
        LEA       VECTORS_CONT(PC),A0
        MOVE.L    (A0)+,D3
        MOVE.W    #$7FFD,D2
CKSUM_LOOP:
        MOVE.W    (A0)+,D1
        ADD.L     D1,D0
        DBF       D2,CKSUM_LOOP
        EOR.L     D3,D0
        JMP       (A6)
ADDRLINE_TEST:
        MOVEQ     #0,D1
        ADDQ.W    #1,A4
        MOVEA.L   A3,A0
        MOVEQ     #1,D2
        MOVEQ     #127,D3
ADDRLINE_TEST_LOOP:
        MOVE.W    D2,(A0)
        MOVE.W    (A0),D1
        EOR.W     D2,D1
        BNE.W     MEMTEST_RETURN
        ROL.W     #1,D2
        DBF       D3,ADDRLINE_TEST_LOOP
        ADDQ.W    #1,A4
        MOVE.W    #$55AA,D2
        MOVEP.W   D2,0(A0)
        MOVEP.W   D2,1(A0)
        MOVE.L    (A0),D1
        EORI.L    #$5555AAAA,D1
        BNE.W     MEMTEST_RETURN
        ADDQ.W    #1,A4
        MOVEQ     #0,D0
        LEA       PAT_DESCRIPTORS(PC),A2
        MOVEM.L   (A2),D2-D6
        LEA       PATTERN_PASS_2(PC),A5
        BRA.W     PATTERN_FILL_VERIFY
PATTERN_PASS_2:
        MOVEM.L   4(A2),D2-D6
        LEA       PATTERN_PASS_3(PC),A5
        BRA.W     PATTERN_FILL_VERIFY
PATTERN_PASS_3:
        MOVEM.L   8(A2),D2-D6
        LEA       PATTERN_TESTS_DONE(PC),A5
        BRA.W     PATTERN_FILL_VERIFY
PATTERN_TESTS_DONE:
        MOVEQ     #0,D1
        MOVE.W    D0,D1
        SWAP      D0
        OR.W      D0,D1
        CMPI.W    #$FFFF,D1
        BNE.S     MEMTEST_RETURN
        ADDQ.W    #1,A4
        MOVEA.L   A3,A0
        MOVEA.L   A0,A1
        MOVEQ     #-1,D2
PATTERN_TESTS_FILL:
        MOVE.W    D2,(A0)+
        DBF       D2,PATTERN_TESTS_FILL
PATTERN_TESTS_VERIFY:
        MOVE.W    (A1)+,D3
        EOR.W     D2,D3
        OR.W      D3,D1
        DBF       D2,PATTERN_TESTS_VERIFY
        BNE.S     MEMTEST_RETURN
        OR.W      D0,D1
MEMTEST_RETURN:
        TST.W     D1
        JMP       (A6)
PATTERN_FILL_VERIFY:
        MOVEM.L   $1C(A2),D1/A0-A1
FILL_LOOP:
        MOVEM.L   D2-D4,(A0)
        ADDA.W    #$000C,A0
FILL_LOOP_DESC:
        MOVEM.L   D4-D6,-(A1)
        DBF       D1,FILL_LOOP
        MOVEM.L   $1C(A2),D1/A0-A1
        SWAP      D1
VERIFY_LOOP:
        MOVEM.L   (A0)+,D5-D7
        EOR.L     D2,D5
        EOR.L     D3,D6
        EOR.L     D4,D7
        OR.L      D5,D6
        OR.L      D6,D7
        OR.L      D7,D0
        DBF       D1,VERIFY_LOOP
        MOVEM.L   (A0)+,D5-D6
        EOR.L     D2,D5
        EOR.L     D3,D6
        OR.L      D5,D6
        OR.L      D6,D0
        JMP       (A5)
PAT_DESCRIPTORS:
        ADD.W     D5,-$4925(A5)
        BLT.S     MEMTEST_RETURN
        ADD.W     D5,-$4925(A5)
        DC.W      $6DB6
        ADD.W     D5,-$4925(A5)
        DC.W      $6DB6
        ADD.W     D5,-$4925(A5)
        BLT.S     FILL_LOOP_DESC
        ADD.W     D5,-$4925(A5)
        MOVE.L    $1555(A1),(A5)
        ORI.W     #0,-(A0)
        ORI.W     #0,-(A2)
