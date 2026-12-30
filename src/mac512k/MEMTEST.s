; MEMTEST.s
; ROM checksum and the RAM address-line test
; $00067A-$00078E
;
; ChecksumRomAndTestMemory adds the ROM words and returns through A6. ADDRLINE_TEST is the rest of
; the power-on RAM test. A4 is the phase code: the caller sets it to 1 for the checksum, and this
; file adds one at each later phase. A failure returns with Z clear. There is no stack: both
; returns are JMP (A6), and the pattern passes return to one another through A5.
;
; Doc:   Inside Macintosh Vol II, Memory Manager
; Apple: the 1994 memory test is a later routine and differs

;---------------------------------------------------------------------------------------------------
; ChecksumRomAndTestMemory                                                                  $00067A
;
; Adds every 16-bit word from $000004 through $00FFFE. MOVE.W #$7FFD,D2 and DBF make 32766 passes,
; which is that range. D3 is the stored checksum, the first long of the ROM. EOR.L D3,D0 leaves 0
; when the sum matches, and the Z flag is the result of that EOR.
;
; In:    A6  return address
; Out:   D0  sum XOR stored checksum. Z set when the ROM matches
; Uses:  D1-D3, A0
;---------------------------------------------------------------------------------------------------
ChecksumRomAndTestMemory:
        MOVEQ     #0,D0
        MOVEQ     #0,D1
        LEA       VECTORS_CONT(PC),A0
        MOVE.L    (A0)+,D3                     ; stored checksum
        MOVE.W    #$7FFD,D2                    ; 32766 words after that long
CKSUM_LOOP:
        MOVE.W    (A0)+,D1
        ADD.L     D1,D0
        DBF       D2,CKSUM_LOOP
        EOR.L     D3,D0
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; ADDRLINE_TEST                                                                             $000694
;
; Phase code in A4 becomes 2. A rotating bit is written to the one word at A3, 128 times, and read
; back. A4 then becomes 3 for the MOVEP check. MOVEP.W of $55AA to 0(A0) writes $55 at byte 0 and
; $AA at byte 2. The same write to 1(A0) fills byte 1 with $55 and byte 3 with $AA. The long at A0
; is therefore $5555AAAA, and EORI.L leaves 0 when the read matches.
;
; A4 becomes 4 and three pattern passes run. Each pass loads five longs from PAT_DESCRIPTORS, at
; offset 0, then 4, then 8. Those longs are rotations of the words $DB6D, $6DB6 and $B6DB. The
; passes return through A5. PATTERN_TESTS_DONE folds the mismatch bits in D0 into D1.
;
; In:    A3  RAM base. A4  phase code. A6  return
; Out:   D1  mismatch bits. Z set when D1 is 0. A4 advanced once per phase
; Uses:  D0, D2-D7, A0-A2, A5
;---------------------------------------------------------------------------------------------------
ADDRLINE_TEST:
        MOVEQ     #0,D1
        ADDQ.W    #1,A4
        MOVEA.L   A3,A0
        MOVEQ     #1,D2
        MOVEQ     #127,D3                      ; 128 writes of the rotating bit
ADDRLINE_TEST_LOOP:
        MOVE.W    D2,(A0)
        MOVE.W    (A0),D1
        EOR.W     D2,D1
        BNE.W     MEMTEST_RETURN
        ROL.W     #1,D2
        DBF       D3,ADDRLINE_TEST_LOOP
        ADDQ.W    #1,A4
        MOVE.W    #$55AA,D2
        MOVEP.W   D2,0(A0)                     ; $55 at byte 0, $AA at byte 2
        MOVEP.W   D2,1(A0)                     ; $55 at byte 1, $AA at byte 3
        MOVE.L    (A0),D1
        EORI.L    #$5555AAAA,D1                ; 0 when both MOVEP writes landed
        BNE.W     MEMTEST_RETURN
        ADDQ.W    #1,A4
        MOVEQ     #0,D0                        ; mismatch bits from the pattern passes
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

;---------------------------------------------------------------------------------------------------
; PATTERN_TESTS_DONE                                                                        $0006F8
;
; ORs the two words of the mismatch accumulator. When that word is $FFFF, A4 is bumped again and
; 65536 words at A3 are filled with $FFFF and read back. DBF of -1 counts those 65536 words.
;
; Out:   D1 tested by MEMTEST_RETURN. Z set when no mismatch bit is set
;---------------------------------------------------------------------------------------------------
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

;---------------------------------------------------------------------------------------------------
; PATTERN_FILL_VERIFY                                                                       $000726
;
; The three longs at offset $1C of the descriptor are the DBF count and the two pointers. Those
; bytes are $2AA91555, $00600000 and $00620000. The low word of the count, $1555, is the fill
; loop. Each pass writes D2-D4 on the way up and D4-D6 on the way down, 12 bytes a side. SWAP
; then uses the high word $2AA9 as the verify count. Differences are ORed into D0. Two longs
; after that counted run are checked the same way.
;
; In:    D2-D6  pattern longs. A2  descriptor. A5  return
; Out:   D0  accumulated mismatch bits
; Uses:  D1, D5-D7, A0, A1
;---------------------------------------------------------------------------------------------------
PATTERN_FILL_VERIFY:
        MOVEM.L   $1C(A2),D1/A0-A1             ; count, ascending pointer, descending pointer
FILL_LOOP:
        MOVEM.L   D2-D4,(A0)
        ADDA.W    #$000C,A0
FILL_LOOP_DESC:
        MOVEM.L   D4-D6,-(A1)
        DBF       D1,FILL_LOOP
        MOVEM.L   $1C(A2),D1/A0-A1
        SWAP      D1                           ; verify count was the high word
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

; The bytes from here to the end of the file are the pattern table. The MOVEM instructions above
; load them. The first 30 bytes are the word cycle $DB6D, $B6DB, $6DB6 repeated five times. The
; last 12 bytes are the count and the two pointers.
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
