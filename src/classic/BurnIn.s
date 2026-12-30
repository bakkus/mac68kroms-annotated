; BurnIn.s
; The burn-in: tests of a new logic board in the factory (OS/StartMgr/USTPram.a, USTNonCritTsts.a)
; $03E9F6-$03F65A
;
; The burn-in does its tests again and again, and keeps the results in the parameter RAM. It has 2
; conditions. PA0 of the VIA is 0, and the parameter RAM has the letters 'chin'. StartTest1 examines
; the first one, and BurnInCheck the second. K.C. Chin wrote the code (USTPram.a:11).
;
; THE PARTS. BurnIn at the start does the cycles. Each test has a routine with a name that starts
; with BI. It writes the numbers of the test and the subtest into the frame, and calls the code
; that does the work:
;
;     bit   test  routine    subtests
;     15    1     BIROM      1 RomTest, 2 StartUpROMTest
;     14    2     BIRAM      1 Mod3Test, 2 ExtRAMTest, 3 DataBusTest
;     13    3     BISCC      1 SCCRegTest, 2 SCCTimerTest, 3 SCCLoopTest
;     12    4     BIVIA      1 VIATest
;     11    5     BISCSI     1 TestSCSI
;     9     7     BIPram     1 PramTest
;     8     8     BISWIM     1 TestSWIM
;
; The first column is the bit in the mask of the tests. The tests of the ROM and the RAM are in
; MEMTEST.s. All others are here. The self-test of the start does not use them.
;
; HOW A TEST RETURNS. A6 has the return address, and not the stack. The result is in D6: 0 = no
; error. BIRdXByte and BIWrXByte, which read and write one byte of the parameter RAM, use the same
; method.
;
; THE RESULTS. The parameter RAM has the number of cycles, the mask of the tests, the counters,
; and the last error code with its test. The table is at BurnIn. A cycle continues after a
; failure. At the end the code goes to the Test Manager in MEMTEST.s. A test computer on
; the serial port can then read the results.
;
; FAULTS. scclp reads the length of its first delay from the RAM. regLoop writes
; only 0 to register 15. StatusRegErr can replace the error code of the test before it.

;---------------------------------------------------------------------------------------------------
; BurnIn                                                                                    $03E9F6
;
; The burn-in: tests of a new logic board that run again and again in the factory. BurnInCheck comes
; here if PA0 of the VIA is 0, and the letters 'chin' are in the parameter RAM. K.C. Chin wrote the
; code. Apple's file USTPram.a (RBIMgr) is a later form of it, for 32 tests and with a copy of the
; data. The parameter RAM has all data of the burn-in. It stays there without power, thus a board
; can stop and start again. At the end the code goes to the Test Manager, which sends a message to a
; test computer each second.
;
; The frame is at $3DE to $3FF, in the part of the exception vectors that is free. Step 3 reads $CC
; to $D9 into the frame:
;        $C8  4 bytes  'chin'
;        $CC  word     number of cycles to run, 0 to $8000. A larger number gives no cycle
;        $CE  word     one bit for each test to run
;        $D0  word     one bit for each test that failed
;        $D2  word     number of cycles that are complete
;        $D4  word     number of cycles without a failure
;        $D6  word     the first cycle with a failure
;        $D8  word     the last cycle with a failure
;        $DA  word     the last test that failed, and its subtest
;        $DC  long     its error code.
;
; Name:  ours (Apple: RBIMgr, USTPram.a:211, a later form with other code)
;---------------------------------------------------------------------------------------------------
BurnIn:
        ; Step 1: find the size of the RAM.
        LEA       BurnIn.sized(PC),A6
        JMP       SizeMem.L
BurnIn.sized:
        TST.L     D6
        BEQ.W     BurnIn.toTestMgr              ; error: D7 still has tmErrVIA1 from StartTest1, thus the message shows a fault of the VIA
        ; Step 2: make the table of the RAM at its end. It has one part: start 0, the length, and -1
        ;         for the end. The stack starts at $400, with 2 copies of the address of the table.
        MOVEA.W   #$400,SP
        MOVEA.L   D6,A1                         ; the end of the RAM
        MOVE.L    #-1,-(A1)                     ; the end of the table
        MOVE.L    D6,-(A1)                      ; the length
        CLR.L     -(A1)                         ; the start
        MOVE.L    A1,(SP)                       ; at $400. No code uses this copy
        MOVE.L    (SP),-(SP)                    ; btChunks
        CLR.W     D7                            ; no error code
        ; Step 3: read the plan and the results from the parameter RAM.
        LEA       BurnIn.cycle(PC),A6
        JMP       BurnIn.makeFrame(PC)          ; makes the frame
        ; Step 4: one cycle. Do each test that has a bit in btRunMask, from bit 15
        ;         (test 1) to bit 0. A rotation by 16 bits gives btRunMask its old value again.
BurnIn.cycle:
        CLR.W     btFailed(SP)
        SUBI.W    #1,btCycles(SP)               ; only in RAM: the parameter RAM keeps the full number
        BMI.W     BurnIn.allDone                ; all cycles are complete
        ADDI.W    #1,btDone(SP)
        MOVE.W    #16,btTest(SP)
        MOVE.W    #-$8000,btMask(SP)            ; bit 15
        BRA.S     BurnIn.select
BurnIn.nextTest:
        ROR.W     btMask(SP)
BurnIn.select:
        SUBI.W    #1,btTest(SP)
        BMI.W     BurnIn.endCycle               ; the end of the cycle
        ROL.W     btRunMask(SP)                 ; the bit of this test goes into the carry
        BCC.S     BurnIn.nextTest               ; do not run it
        MOVEQ     #0,D0
        MOVE.W    btTest(SP),D0
        LSL.W     #1,D0
        LEA       BurnIn.tests(PC),A2
        MOVE.W    0(A2,D0.W),D0                 ; the offset of the test
        LEA       0(A2,D0.W),A2
        LEA       BurnIn.tested(PC),A6          ; each test returns to A6, with the error code in D6
        JMP       (A2)
BurnIn.tested:
        TST.L     D6
        BEQ.S     BurnIn.nextTest               ; no error
        ; Step 5: a test failed. Write the cycle, the test and the error code to the parameter RAM.
        LEA       BurnIn.logFailure(PC),A6
        JMP       ClkWpOff.L                    ; removes the write protection
BurnIn.logFailure:
        ADDI.W    #1,btFailed(SP)
        MOVE.W    btDone(SP),btLastFail(SP)
        MOVE.W    btFirstFail(SP),D2
        BNE.S     BurnIn.notFirst               ; not the first failure
        MOVE.L    #btRamFirst,D3
        MOVE.W    btDone(SP),btFirstFail(SP)
        LEA       btFirstFail,A1                ; LEA and ADDA, in the place of LEA btFirstFail(SP),A1
        ADDA.L    SP,A1
        BRA.S     BurnIn.logByte                ; write 10 bytes: from btFirstFail to btResult
BurnIn.notFirst:
        MOVE.L    #btRamLast,D3
        LEA       btLastFail,A1                 ; write 8 bytes: from btLastFail to btResult
        ADDA.L    SP,A1
BurnIn.logByte:
        CMPI.B    #btRamEnd,D3
        BEQ.S     BurnIn.logMask
        MOVE.B    (A1)+,D2
        MOVE.L    D3,D1
        ADDI.B    #1,D3
        LEA       BurnIn.logByte(PC),A6
        JMP       BIWrXByte(PC)
BurnIn.logMask:
        MOVE.L    #btRamFailMask,D3
        MOVE.W    btFailMask(SP),D2
        OR.W      btMask(SP),D2                 ; add the bit of this test
        MOVE.W    D2,btFailMask(SP)
        LEA       btFailMask,A1
        ADDA.L    SP,A1
BurnIn.maskByte:
        CMPI.B    #btRamFailMask+2,D3
        BEQ.W     BurnIn.nextTest
        MOVE.B    (A1)+,D2
        MOVE.L    D3,D1
        ADDI.B    #1,D3
        LEA       BurnIn.maskByte(PC),A6
        JMP       BIWrXByte(PC)
        ; Step 6: the end of a cycle. If all tests were good, write the 2 counters to the parameter
        ;         RAM. After a cycle with a failure the code writes nothing. The parameter RAM gets
        ;         the number of cycles at the next good cycle, or at the end.
BurnIn.endCycle:
        TST.W     btFailed(SP)
        BNE.W     BurnIn.cycle
        LEA       BurnIn.passed(PC),A6
        JMP       ClkWpOff.L                    ; removes the write protection
BurnIn.passed:
        ADDI.W    #1,btPasses(SP)
        MOVE.L    #btRamDone,D3
        LEA       btDone,A1
        ADDA.L    SP,A1
BurnIn.passByte:
        CMPI.B    #btRamDone+4,D3               ; btDone and btPasses
        BEQ.W     BurnIn.cycle
        MOVE.B    (A1)+,D2
        MOVE.L    D3,D1
        ADDI.B    #1,D3
        LEA       BurnIn.passByte(PC),A6
        JMP       BIWrXByte(PC)
        ; Step 7: all cycles are complete. Write the number of cycles.
BurnIn.allDone:
        MOVE.L    #btRamDone,D3
        LEA       btDone,A1
        ADDA.L    SP,A1
BurnIn.doneByte:
        CMPI.B    #btRamDone+2,D3
        BEQ.S     BurnIn.toTestMgr
        MOVE.B    (A1)+,D2
        MOVE.L    D3,D1
        ADDI.B    #1,D3
        LEA       BurnIn.doneByte(PC),A6
        JMP       BIWrXByte(PC)
        ; Step 8: go to the Test Manager. It sends the message *APPLE* with the minor code D6 and
        ;         the major code D7 each second. After a burn-in that is complete, the minor code is
        ;         87654321 and the major code is 0, also if tests failed. The test computer must
        ;         read the results from the parameter RAM.
BurnIn.toTestMgr:
        BSET      #tmMsgQ,D7
        BSET      #tmTimer,D7
        TST.W     D7
        BNE.S     BurnIn.message                ; an error before the first test
        MOVE.L    #btGood,D6
BurnIn.message:
        MOVE.W    #tmSecond,D4                  ; the counter for 1 second, in the high word
        SWAP      D4
        LEA       BurnIn.timerOn(PC),A6
        JMP       StartTimer_MEMTEST.L
BurnIn.timerOn:
        JMP       TMRestart.L
        ; A subroutine: makes the frame. It reads $D9 to $CC from the parameter RAM, from the last
        ; byte to the first. MOVE.B to -(SP) subtracts 2 from SP, and writes only 1 byte. Thus the
        ; routine writes the odd byte with -1(SP) first, and then the even byte with -(SP). D4 tells
        ; which one is next. In: A6 is the return address. Uses: D0-D5, A0, A3, A5, A6, and SP goes
        ; to the start of the frame.
BurnIn.makeFrame:
        MOVEA.L   A6,A5
        MOVE.L    SP,D0
        SUBI.L    #6,D0                         ; space for btTestID and btResult
        MOVEA.L   D0,SP
        MOVE.B    #1,D4                         ; the first byte is an odd one
        MOVE.L    #btRamLast+1,D5
BurnIn.readByte:
        CMPI.B    #btRamPlan-1,D5
        BEQ.S     BurnIn.frameRead
        MOVE.L    D5,D1
        SUBI.B    #1,D5
        LEA       BurnIn.gotByte(PC),A6
        JMP       BIRdXByte(PC)
BurnIn.gotByte:
        EORI.B    #1,D4
        BEQ.S     BurnIn.oddByte                ; the odd byte
        MOVE.B    D2,-(SP)
        BRA.S     BurnIn.readByte
BurnIn.oddByte:
        MOVE.B    D2,-1(SP)
        BRA.S     BurnIn.readByte
BurnIn.frameRead:
        MOVE.L    SP,D0
        SUBI.L    #btCycles,D0                  ; space for the fields before btCycles
        MOVEA.L   D0,SP
        JMP       (A5)
        ; The tests, by the number of their bit in btRunMask. Bit 15 is test 1 and bit 8 is test 8.
        ; Bit 10 has no test: in Apple's later list the test between SCSI and the parameter RAM is
        ; that of the sound chip ASC.
BurnIn.tests:
        DC.W      BINoTest-BurnIn.tests,BINoTest-BurnIn.tests,BINoTest-BurnIn.tests,BINoTest-BurnIn.tests ; bits 0 to 3
        DC.W      BINoTest-BurnIn.tests,BINoTest-BurnIn.tests,BINoTest-BurnIn.tests,BINoTest-BurnIn.tests ; bits 4 to 7
        DC.W      BISWIM-BurnIn.tests           ; bit 8: test 8, the SWIM
        DC.W      BIPram-BurnIn.tests           ; bit 9: test 7, the parameter RAM
        DC.W      BINoTest-BurnIn.tests         ; bit 10
        DC.W      BISCSI-BurnIn.tests           ; bit 11: test 5, the SCSI chip
        DC.W      BIVIA-BurnIn.tests            ; bit 12: test 4, the VIA
        DC.W      BISCC-BurnIn.tests            ; bit 13: test 3, the SCC
        DC.W      BIRAM-BurnIn.tests            ; bit 14: test 2, the RAM
        DC.W      BIROM-BurnIn.tests            ; bit 15: test 1, the ROM

;---------------------------------------------------------------------------------------------------
; BINoTest                                                                                  $03EBE6
;
; A test of the burn-in that does nothing, for the bits that have no test.
;
; In:    A6.L  the return address
; Out:   D6.L  0
; Uses:  D6
; Name:  ours
;---------------------------------------------------------------------------------------------------
BINoTest:
        MOVEQ     #0,D6
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; BIROM                                                                                     $03EBEA
;
; Test 1 of the burn-in, the ROM. Subtest 1 compares the sums of the even and the odd bytes, and
; subtest 2 the sum of all words. The 2 subtests read only the first 256 KB.
;
; In:    A6.L  the return address
;        SP    the frame of the burn-in
; Out:   D6.L  0, or the error code: the mask of RomTest, or the difference of the sum in
;              StartUpROMTest (exclusive OR)
;        btTestID, btResult
; Uses:  D0-D6, A0-A2
; Name:  ours. BIRomTest of Apple (USTPram.a:1133) has other code
;---------------------------------------------------------------------------------------------------
BIROM:
        MOVEQ     #0,D6
        MOVE.L    A6,btReturn(SP)
        MOVE.W    #$101,btTestID(SP)            ; test 1, subtest 1
        LEA       BIROM.bytesDone(PC),A6
        JMP       RomTest.L
BIROM.bytesDone:
        TST.L     D6
        BNE.S     BIROM.store                   ; error
        MOVE.W    #$102,btTestID(SP)            ; test 1, subtest 2
        LEA       BIROM.wordsDone(PC),A6
        JMP       StartUpROMTest.L
BIROM.wordsDone:
        TST.L     D6
        BNE.S     BIROM.badSum
        CLR.L     btResult(SP)
        BRA.S     BIROM.store
BIROM.badSum:
        MOVE.L    D1,D6                         ; the bits of the sum that are different
BIROM.store:
        MOVE.L    D6,btResult(SP)
        MOVEA.L   btReturn(SP),A6
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; BIRAM                                                                                     $03EC26
;
; Test 2 of the burn-in, the RAM. Subtest 1 is the fast test, subtest 2 is the full test, and
; subtest 3 is a test of the data lines. Subtests 1 and 2 change the RAM from the end of the frame
; ($400) to the table of the RAM. Subtest 3 changes bytes 0 to 7.
;
; In:    A6.L  the return address
;        SP    the frame of the burn-in
; Out:   D6.L  0, or the error code: a mask of the bad data lines
;        btTestID, btResult
; Uses:  D0-D6, A0-A4
; Name:  ours. BIRamTest of Apple (USTPram.a:1179) has other code
;---------------------------------------------------------------------------------------------------
BIRAM:
        MOVEQ     #0,D6
        MOVE.L    A6,btReturn(SP)
        MOVE.W    #$201,btTestID(SP)            ; test 2, subtest 1
        MOVEA.L   btChunks(SP),A3
BIRAM.fast:
        TST.L     (A3)                          ; -1: the end of the table
        BMI.S     BIRAM.full
        BSR.W     BINextChunk                   ; A0 and A1 = the start and the end
        LEA       BIRAM.fastDone(PC),A6
        JMP       Mod3Test.L
BIRAM.fastDone:
        TST.L     D6
        BNE.S     BIRAM.store
        BRA.S     BIRAM.fast
BIRAM.full:
        MOVE.W    #$202,btTestID(SP)            ; test 2, subtest 2
        MOVEA.L   btChunks(SP),A3
BIRAM.nextFull:
        TST.L     (A3)
        BMI.S     BIRAM.lines
        BSR.W     BINextChunk
        LEA       BIRAM.fullDone(PC),A6
        JMP       ExtRAMTest.L
BIRAM.fullDone:
        TST.L     D6
        BNE.S     BIRAM.store
        BRA.S     BIRAM.nextFull
BIRAM.lines:
        MOVE.W    #$203,btTestID(SP)            ; test 2, subtest 3
        LEA       BIRAM.linesDone(PC),A6
        JMP       DataBusTest.L
BIRAM.linesDone:
        CLR.L     btResult(SP)
BIRAM.store:
        MOVE.L    D6,btResult(SP)
        MOVEA.L   btReturn(SP),A6
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; BINextChunk                                                                               $03EC8A
;
; Gets the next part of the RAM from the table, without the frame of the burn-in and the table.
;
; In:    A3.L  the entry in the table: start and length
;        4(SP)  the frame of the burn-in. The return address is before it
; Out:   A0.L  the start
;        A1.L  the end
;        A3.L  the next entry
; Uses:  D0, A0, A1, A3
; Name:  ours
;---------------------------------------------------------------------------------------------------
BINextChunk:
        MOVE.L    (A3),D0
        CMP.L     SP,D0
        BGT.S     BINextChunk.above             ; the part is above the stack
        LEA       btSize+4,A0                   ; the end of the frame, $400
        ADDA.L    SP,A0
        TST.L     (A3)+                         ; only adds 4 to A3
        BRA.S     BINextChunk.end
BINextChunk.above:
        MOVEA.L   (A3)+,A0
BINextChunk.end:
        ADD.L     (A3)+,D0                      ; start + length
        CMP.L     btChunks+4(SP),D0             ; not into the table
        BGT.S     BINextChunk.limit
        MOVEA.L   D0,A1
        BRA.S     BINextChunk.done
BINextChunk.limit:
        MOVEA.L   btChunks+4(SP),A1
BINextChunk.done:
        RTS

;---------------------------------------------------------------------------------------------------
; BISCC                                                                                     $03ECAE
;
; Test 3 of the burn-in, the SCC. Subtest 1 is for the registers, subtest 2 for the timer, and
; subtest 3 is the loopback test.
;
; In:    A6.L  the return address
;        SP    the frame of the burn-in
; Out:   D6.L  0, or the error code of the test. btResult has it in the high byte
;        btTestID, btResult
; Uses:  D0-D6, A0-A3
; Name:  ours
;---------------------------------------------------------------------------------------------------
BISCC:
        MOVEQ     #0,D6
        MOVE.L    A6,btReturn(SP)
        MOVE.W    #$301,btTestID(SP)            ; test 3, subtest 1
        LEA       BISCC.registersDone(PC),A6
        JMP       SCCRegTest(PC)
BISCC.registersDone:
        TST.L     D6
        BNE.S     BISCC.store
        MOVE.W    #$302,btTestID(SP)            ; test 3, subtest 2
        LEA       BISCC.timerDone(PC),A6
        JMP       SCCTimerTest(PC)
BISCC.timerDone:
        TST.L     D6
        BNE.S     BISCC.store
        MOVE.W    #$303,btTestID(SP)            ; test 3, subtest 3
        LEA       BISCC.store(PC),A6
        JMP       SCCLoopTest(PC)
BISCC.store:
        CLR.L     btResult(SP)
        MOVE.B    D6,btResult(SP)
        MOVEA.L   btReturn(SP),A6
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; BIVIA                                                                                     $03ECF0
;
; Test 4 of the burn-in, the VIA.
;
; In:    A6.L  the return address
;        SP    the frame of the burn-in
; Out:   D6.L  0, or the error code of VIATest. btResult has it in the high byte
;        btTestID, btResult
; Uses:  D0, D2-D6, A0, A2, SR
; Name:  ours
;---------------------------------------------------------------------------------------------------
BIVIA:
        MOVEQ     #0,D6
        MOVE.L    A6,btReturn(SP)
        MOVE.W    #$401,btTestID(SP)            ; test 4, subtest 1
        LEA       BIVIA.store(PC),A6
        JMP       VIATest(PC)
BIVIA.store:
        CLR.L     btResult(SP)
        MOVE.B    D6,btResult(SP)
        MOVEA.L   btReturn(SP),A6
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; BISCSI                                                                                    $03ED0E
;
; Test 5 of the burn-in, the SCSI chip.
;
; In:    A6.L  the return address
;        SP    the frame of the burn-in
; Out:   D6.L  0, or the error code of TestSCSI. btResult has it in the high byte
;        btTestID, btResult
; Uses:  D0, D1, D6, A0, A1
; Name:  ours
;---------------------------------------------------------------------------------------------------
BISCSI:
        MOVEQ     #0,D6
        MOVE.L    A6,btReturn(SP)
        MOVE.W    #$501,btTestID(SP)            ; test 5, subtest 1
        LEA       BISCSI.store(PC),A6
        JMP       TestSCSI(PC)
BISCSI.store:
        CLR.L     btResult(SP)
        MOVE.B    D6,btResult(SP)
        MOVEA.L   btReturn(SP),A6
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; BIPram                                                                                    $03ED2C
;
; Test 7 of the burn-in, the parameter RAM.
;
; In:    A6.L  the return address
;        SP    the frame of the burn-in
; Out:   D6.L  0, or the error code of PramTest
;        btTestID, btResult
; Uses:  D0-D6, A0, A2, A3, A5
; Name:  ours
;---------------------------------------------------------------------------------------------------
BIPram:
        MOVEQ     #0,D6
        MOVE.L    A6,btReturn(SP)
        MOVE.W    #$701,btTestID(SP)            ; test 7, subtest 1
        LEA       BIPram.store(PC),A6
        JMP       PramTest(PC)
BIPram.store:
        CLR.L     btResult(SP)
        MOVE.L    D6,btResult(SP)
        MOVEA.L   btReturn(SP),A6
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; BISWIM                                                                                    $03ED4A
;
; Test 8 of the burn-in, the disk chip.
;
; In:    A6.L  the return address
;        SP    the frame of the burn-in
; Out:   D6.L  0, or the error code of TestSWIM
;        btTestID, btResult
; Uses:  D0-D4, D6, A0-A2, A5
; Name:  ours
;---------------------------------------------------------------------------------------------------
BISWIM:
        MOVEQ     #0,D6
        MOVE.L    A6,btReturn(SP)
        MOVE.W    #$801,btTestID(SP)            ; test 8, subtest 1
        LEA       BISWIM.store(PC),A6
        JMP       TestSWIM(PC)
BISWIM.store:
        CLR.L     btResult(SP)
        MOVE.L    D6,btResult(SP)
        MOVEA.L   btReturn(SP),A6
        JMP       (A6)
BurnInSign:
        ; The letters in the parameter RAM that start the burn-in, the name of the programmer.
        ; BurnInCheck looks for them.
        DC.B      'chin'

;---------------------------------------------------------------------------------------------------
; SCCResetA                                                                                 $03ED6C
;
; Resets the SCC, and gives the addresses of channel A for the other SCC tests. The first
; instruction has no effect. In Apple's later source the routine there also gets the address of the
; VIA.
;
; Out:   A0.L  the address to write to the control register of channel A
;        A1.L  the address to read it
; Uses:  D0, D2, A0-A2
; Name:  ours. Apple: USTNonCritTsts.a:613 (GetSCCVIABases) and 641
;---------------------------------------------------------------------------------------------------
SCCResetA:
        MOVEA.L   #VBase,A0                     ; no effect
        MOVEA.L   #SCCWBase,A0
        MOVEA.L   #SCCRBase,A1
        ADDQ.W    #aCtl,A0
        ADDQ.W    #aCtl,A1
        LEA       ResetTbl_NonCrit(PC),A2
        BSR.S     writescc_NonCrit
        RTS

;---------------------------------------------------------------------------------------------------
; Restore_NonCrit                                                                           $03ED8A
;
; Resets the SCC and sets the 2 channels to the state for the interrupts of the carrier lines.
;
; Out:   A0.L  the address to write to the control register of channel B
;        A1.L  the address to read it
; Uses:  D0, D2, A0-A2
; Name:  Apple, USTNonCritTsts.a:640 (Restore)
; Apple: OS/StartMgr/USTNonCritTsts.a:640-650
;---------------------------------------------------------------------------------------------------
Restore_NonCrit:
        BSR.S     SCCResetA
        LEA       DefaultTbl_NonCrit(PC),A2
        BSR.S     writescc_NonCrit
        SUBQ.W    #aCtl,A0                      ; channel B
        SUBQ.W    #aCtl,A1
        LEA       DefaultTbl_NonCrit(PC),A2
        BSR.S     writescc_NonCrit
        RTS

;---------------------------------------------------------------------------------------------------
; writescc_NonCrit                                                                          $03ED9E
;
; Writes the bytes of a table to a control register of the SCC. The table has pairs: the number of a
; register and its value. A read of the register first makes sure that the next byte is a number and
; not a value.
;
; In:    A0.L  the address to write
;        A1.L  the address to read
;        A2.L  the table. Its first word is the number of bytes - 1
; Out:   A2.L  the end of the table
; Uses:  D0, D2, A2
; Name:  Apple, USTNonCritTsts.a:659 (writescc)
; Apple: OS/StartMgr/USTNonCritTsts.a:659-665
;---------------------------------------------------------------------------------------------------
writescc_NonCrit:
        MOVE.W    (A2)+,D0
        MOVE.B    (A1),D2
writescc_NonCrit.loop:
        MOVE.W    (SP),(SP)                     ; the SCC must have time between 2 bytes
        MOVE.B    (A2)+,(A0)
        DBF       D0,writescc_NonCrit.loop
        RTS

;---------------------------------------------------------------------------------------------------
; scclp                                                                                     $03EDAC
;
; Sends the 255 bytes from $FE to 0 through one channel of the SCC. The chip is in loopback mode: it
; receives the bytes that it sends.
;
; The first instruction has a fault. It reads a number for the delay from the RAM at $1A00. In
; Apple's later source the number is a constant, thus there is no # here. After the full RAM test
; this address has 0, and there is no delay.
;
; In:    A0.L, A1.L  the addresses to write and to read
; Out:   D6.L, Z  0 = no error
;              1 = the transmit buffer does not become empty
;              2 = the byte does not go out
;              3 = no byte comes in
;              4 = an incorrect byte
;              5 = a parity, overrun or framing error
; Uses:  D0-D3, D6
; Name:  Apple, USTNonCritTsts.a:679
; Apple: OS/StartMgr/USTNonCritTsts.a:679-732 (later, with 8 bytes)
;---------------------------------------------------------------------------------------------------
scclp:
        MOVE.W    $1A00,D0                      ; a fault: must be #$1A00
scclp.wait:
        DBF       D0,scclp.wait
        TST.B     sccData(A1)                   ; a byte that came before
        MOVE.W    #$FE,D1
scclp.scclp1:
        MOVEQ     #-1,D3                        ; time limit
        MOVEQ     #0,D6
        MOVE.B    #$30,(A0)                     ; command: clear the error bits
        MOVE.B    (SP),(SP)                     ; a delay
scclp.waitE:
        BTST      #2,(A1)                       ; the transmit buffer is empty?
        BNE.S     scclp.sccout
        DBF       D3,scclp.waitE
        MOVEQ     #1,D6
        BRA.S     scclp.scclxit
scclp.sccout:
        MOVE.B    D1,sccData(A0)
        MOVEQ     #-1,D3
scclp.waitT:
        MOVE.B    #1,(A0)                       ; read register 1
        MOVE.W    (SP),(SP)
        BTST      #0,(A1)                       ; bit 0: all bits are out
        BNE.S     scclp.chkrda
        DBF       D3,scclp.waitT
        MOVEQ     #2,D6
        BRA.S     scclp.scclxit
scclp.chkrda:
        MOVE.W    #-1,D3                        ; the byte went out
scclp.waitR:
        BTST      #0,(A1)                       ; a byte came in?
        BNE.S     scclp.sccin
        DBF       D3,scclp.waitR
        MOVEQ     #3,D6
        BRA.S     scclp.scclxit
scclp.sccin:
        MOVE.B    sccData(A1),D2
        CMP.B     D1,D2
        BEQ.S     scclp.check
        MOVEQ     #4,D6
        BRA.S     scclp.scclxit
scclp.check:
        MOVE.B    #1,(A0)                       ; read register 1
        MOVE.W    (SP),(SP)
        MOVE.B    (A1),D2
        ANDI.B    #$70,D2                       ; framing, overrun and parity
        BEQ.S     scclp.next
        MOVEQ     #5,D6
        BRA.S     scclp.scclxit
scclp.next:
        DBF       D1,scclp.scclp1               ; the next byte
scclp.scclxit:
        RTS

;---------------------------------------------------------------------------------------------------
; SCCLoopTest                                                                               $03EE24
;
; Subtest 3 of BISCC: the loopback test of channel A and then channel B.
;
; In:    A6 is the return address.
; Out:   D6.L is 0 or the error code of scclp, plus $10 for channel B.
; Uses:  D0-D3, D6, A0-A2
; Apple: OS/StartMgr/USTNonCritTsts.a:754-805 (SCCLoopTest).
;---------------------------------------------------------------------------------------------------
SCCLoopTest:
        MOVE.W    SR,-(SP)
        MOVE.W    #$2700,SR                     ; interrupts off
        BSR.W     SCCResetA
        LEA       MainTbl_NonCrit(PC),A2
        BSR.W     writescc_NonCrit              ; the clock, 8 bits, and 9600 baud
        LEA       LoopTbl_NonCrit(PC),A2
        BSR.W     writescc_NonCrit              ; loopback mode
        BSR.W     scclp
SCCLoopTest.loopDone:
        BNE.S     SCCLoopTest.ExitTest          ; an error in channel A
        BSR.W     SCCResetA
        SUBQ.W    #aCtl,A1                      ; channel B
        SUBQ.W    #aCtl,A0
        LEA       MainTbl_NonCrit(PC),A2
        BSR.W     writescc_NonCrit
        LEA       LoopTbl_NonCrit(PC),A2
        BSR.W     writescc_NonCrit
        BSR.W     scclp
        BEQ.S     SCCLoopTest.ExitTest          ; no error
        ADDI.W    #$10,D6
SCCLoopTest.ExitTest:
        BSR.W     Restore_NonCrit
        MOVE.W    (SP)+,SR
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; regLoop                                                                                   $03EE6E
;
; Writes 256 values to a register of the SCC and reads each one back.
;
; For register 15 the test has a fault. The mask is $FA, and the code clears bit 0 of the value
; before each write. Then it adds 1. Thus the value is always 0, and the test never writes a
; different one. Apple's later source has the same fault.
;
; In:    A0.L, A1.L  the addresses to write and to read
;        D2.B  the number of the register
;        D3.B  the bits that the test can write and read
; Out:   D6.L, Z  0 = no error, 1 = error
; Uses:  D0, D1, D4-D6
; Name:  Apple, USTNonCritTsts.a:831
; Apple: OS/StartMgr/USTNonCritTsts.a:831-883 (later, with a different error code)
;---------------------------------------------------------------------------------------------------
regLoop:
        MOVEQ     #0,D6
        MOVE.W    #$FF,D1
        CLR.W     D4
        MOVE.B    (A1),D0                       ; the next byte is a register number
        MOVE.W    (SP),(SP)                     ; a delay
        MOVE.B    D2,(A0)
        MOVE.W    (SP),(SP)
        MOVE.B    (A1),D5                       ; keep the old value
        MOVE.W    (SP),(SP)
regLoop.Loop:
        MOVE.B    D2,(A0)                       ; the register number, for the write
        MOVE.W    (SP),(SP)
        AND.B     D3,D4
        MOVE.B    D4,(A0)                       ; the value
        MOVE.W    (SP),(SP)
        MOVE.B    D2,(A0)                       ; the register number, for the read
        MOVE.W    (SP),(SP)
        MOVE.B    (A1),D0
        AND.B     D3,D0
        CMP.B     D4,D0
        BNE.S     regLoop.Fail
        ADDQ.W    #1,D4
        DBF       D1,regLoop.Loop
        BRA.S     regLoop.Pass
regLoop.Fail:
        MOVEQ     #1,D6                         ; the value is not the same
regLoop.Pass:
        MOVE.B    D2,(A0)                       ; the register number, for the write
        MOVE.W    (SP),(SP)
        MOVE.B    D5,(A0)                       ; the old value
        TST.W     D6
        RTS

;---------------------------------------------------------------------------------------------------
; SCCRegTest                                                                                $03EEAC
;
; Subtest 1 of BISCC: the registers that a program can write and read. These are 2, 12, 13 and 15 in
; each channel.
;
; In:    A6 is the return address.
; Out:   D6.L is 0 or 1.
; Uses:  D0-D6, A0-A2
; Apple: OS/StartMgr/USTNonCritTsts.a:906-941 (SCCRegTest).
;---------------------------------------------------------------------------------------------------
SCCRegTest:
        BSR.W     SCCResetA
        LEA       regtests(PC),A2
SCCRegTest.loopA:
        MOVE.B    (A2),D2                       ; the register number
        BMI.S     SCCRegTest.chB                ; the end of the table
        MOVE.B    1(A2),D3                      ; the mask
        ADDQ.W    #2,A2
        BSR.S     regLoop
        BNE.S     SCCRegTest.regAXit
        BRA.S     SCCRegTest.loopA
SCCRegTest.chB:
        LEA       bregtests(PC),A2
        SUBQ.W    #aCtl,A0
        SUBQ.W    #aCtl,A1
SCCRegTest.loopB:
        MOVE.B    (A2),D2                       ; the next register of channel B
        BPL.S     SCCRegTest.testB
        BRA.S     SCCRegTest.regAXit
SCCRegTest.testB:
        MOVE.B    1(A2),D3
        ADDQ.W    #2,A2
        BSR.S     regLoop
        BNE.S     SCCRegTest.regAXit
        BRA.S     SCCRegTest.loopB
SCCRegTest.regAXit:
        BSR.W     Restore_NonCrit               ; also from channel B
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; SCCTimerTest                                                                              $03EEE4
;
; Subtest 2 of BISCC: the timer of the SCC. The baud rate generator counts from $FFFF to 0 and makes
; an interrupt. The test measures the time from the first interrupt to the second one with the loop
; counter D0.
;
; In:    A6 is the return address.
; Out:   D6.L is 0, or an error code: 1 = no first interrupt, 2 = no second one, 3 = too slow, 4 =
;        too fast.
; Uses:  D0-D3, D6, A0-A3
; Apple: OS/StartMgr/USTNonCritTsts.a:1061-1138 (SCCTimerTest, for more machines).
;---------------------------------------------------------------------------------------------------
SCCTimerTest:
        MOVE.W    SR,-(SP)
        MOVE.W    #$2700,SR
        MOVEA.W   #AutoInt2,A3                  ; the interrupt vector of the SCC
        MOVE.L    (A3),-(SP)
        LEA       LocalSCCInt(PC),A0
        MOVE.L    A0,(A3)
        BSR.W     SCCResetA
        LEA       TimerTbl_NonCrit(PC),A2
        BSR.W     writescc_NonCrit
        MOVEQ     #1,D6
        MOVEQ     #-1,D1                        ; the number of interrupts - 1
        MOVE.L    #$50000,D0                    ; time limit for the 2 interrupts
        MOVE.W    #$2100,SR                     ; permit the interrupts of the SCC, level 2
SCCTimerTest.waitFirst:
        TST.W     D1
        BEQ.S     SCCTimerTest.waitSecond
        SUBQ.L    #1,D0
        BNE.S     SCCTimerTest.waitFirst
        BRA.S     SCCTimerTest.intexit
SCCTimerTest.waitSecond:
        TST.W     D1
        BNE.S     SCCTimerTest.intdone
        SUBQ.L    #1,D0
        BNE.S     SCCTimerTest.waitSecond
        MOVEQ     #2,D6
        BRA.S     SCCTimerTest.intexit
SCCTimerTest.intdone:
        MOVE.W    #$2700,SR                     ; interrupts off
        SUB.L     D2,D3                         ; the number of loops between the 2 interrupts
        MOVEQ     #3,D6
        CMPI.L    #$10000,D3
        BGT.S     SCCTimerTest.intexit
        MOVEQ     #4,D6
        CMPI.L    #$100,D3
        BLT.S     SCCTimerTest.intexit
        MOVEQ     #0,D6
SCCTimerTest.intexit:
        BSR.W     SCCResetA
        MOVE.W    #$2700,SR
        MOVEA.W   #AutoInt2,A3
        MOVE.L    (SP)+,(A3)
        MOVE.W    (SP)+,SR
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; LocalSCCInt                                                                               $03EF54
;
; The interrupt handler of SCCTimerTest. It counts the interrupts, and keeps the loop counter for
; the first and the last one.
;
; In:    D0.L  the loop counter
;        D1.W  the number of interrupts - 1
; Out:   D1.W  one more
;        D3.L  the loop counter at the first interrupt
;        D2.L  the loop counter at this one
; Uses:  D1-D3, A0
; Name:  Apple, USTNonCritTsts.a:1144
; Apple: OS/StartMgr/USTNonCritTsts.a:1144-1153
;---------------------------------------------------------------------------------------------------
LocalSCCInt:
        MOVEA.L   #SCCWBase,A0
        MOVE.B    #$10,aCtl(A0)                 ; command: reset the interrupts of channel A
        MOVE.B    #$10,(A0)                     ; the same for channel B
        MOVE.L    D0,D2
        TST.W     D1
        BPL.S     LocalSCCInt.notFirst
        MOVE.L    D2,D3                         ; the first interrupt
LocalSCCInt.notFirst:
        ADDQ.W    #1,D1
        MOVE.L    A0,-(SP)
        LEA       VBase,A0
        TST.B     vIER(A0)                      ; a read of the VIA waits for its slow clock: a delay
        TST.B     vIFR(A0)
        MOVEA.L   (SP)+,A0
        RTE
MainTbl_NonCrit:
        ; The tables for writescc_NonCrit: the number of bytes - 1, and then the pairs of register
        ; and value.
        DC.W      ResetTbl_NonCrit-MainTbl_NonCrit-3
        DC.B      9,0                           ; no interrupts
        DC.B      4,$4C                         ; clock * 16, 2 stop bits, no parity
        DC.B      11,$50                        ; the baud rate generator gives the clock
        DC.B      15,0                          ; no interrupts of the lines
        DC.B      12,10                         ; the baud rate, low byte
        DC.B      13,0                          ; the high byte
        DC.B      14,1                          ; the baud rate generator on
        DC.B      3,$C1                         ; receive 8 bits
        DC.B      5,$6A                         ; send 8 bits
ResetTbl_NonCrit:
        DC.W      DefaultTbl_NonCrit-ResetTbl_NonCrit-3
        DC.B      9,$C0                         ; reset of the full chip
DefaultTbl_NonCrit:
        DC.W      LoopTbl_NonCrit-DefaultTbl_NonCrit-3
        DC.B      15,8                          ; interrupt for a change of the carrier line
        DC.B      1,1                           ; interrupts of the lines on
        DC.B      0,$10                         ; reset the interrupts of the lines
        DC.B      9,8                           ; interrupts of the chip on
LoopTbl_NonCrit:
        DC.W      TimerTbl_NonCrit-LoopTbl_NonCrit-3
        DC.B      14,$11                        ; the baud rate generator on, loopback mode
        DC.B      5,$68                         ; send 8 bits, without the signal RTS
TimerTbl_NonCrit:
        DC.W      regtests-TimerTbl_NonCrit-3
        DC.B      9,10                          ; interrupts of the chip on, without a vector
        DC.B      12,$FF                        ; the counter starts at $FFFF
        DC.B      13,$FF                        ; its high byte
        DC.B      14,3                          ; the baud rate generator on, with the clock of the chip
        DC.B      15,2                          ; interrupt at the count 0
        DC.B      0,$10                         ; reset the interrupts of the lines
        DC.B      1,1                           ; interrupts of the lines on
regtests:
        ; For SCCRegTest: the register, and the bits to test. This is channel A.
        DC.B      2,$FF                         ; interrupt vector
        DC.B      12,$FF                        ; baud rate, low byte
        DC.B      13,$FF                        ; the high byte
        DC.B      15,$FA                        ; interrupts of the lines: bits 0 and 2 are always 0
        DC.B      -1,-1                         ; the end of the list
bregtests:
        ; Channel B. A read of its register 2 also gives the state of the interrupts, thus the mask
        ; is 0.
        DC.B      2,0
        DC.B      12,$FF
        DC.B      13,$FF
        DC.B      15,$FA
        DC.B      -1,-1

;---------------------------------------------------------------------------------------------------
; VIATest                                                                                   $03EFCE
;
; Test 4 of the burn-in: timer 1, timer 2 and the vertical retrace interrupt of the VIA. The test
; starts the 2 timers and waits for 10 vertical retraces, 150 to 166 ms. LocalVIA1Int counts the
; interrupts. In part 1, timer 1 starts again after each period, and there must be 128 to 207 of its
; interrupts. In part 2 it gives only one interrupt. Timer 2 gives one interrupt in each part. The
; test returns with the interrupt mask at level 3, not at 7.
;
; In:    A6 is the return address.
; Out:   D6.L is 0, or the step that failed:
;        1, 10   no vertical retrace
;        2       not 10 vertical retraces
;        3, 11   no interrupt of timer 1
;        4, 5    too few or too many interrupts of timer 1
;        6, 13   no interrupt of timer 2
;        7, 14   more than one interrupt of timer 2
;        8       timer 1 stops at 0
;        9, 15   timer 2 stops at 0
;        12      more than one interrupt of timer 1
; Uses:  D0, D2-D6, A0, A2, SR
; Apple: OS/StartMgr/USTNonCritTsts.a:1229-1382.
;---------------------------------------------------------------------------------------------------
VIATest:
        MOVEA.W   #AutoInt1,A2                  ; the interrupt vector of the VIA
        MOVE.L    (A2),-(SP)
        LEA       LocalVIA1Int(PC),A0
        MOVE.L    A0,(A2)
        MOVEQ     #0,D6                         ; no error
        MOVEA.L   #VBase,A0
        ANDI.B    #$1F,vACR(A0)                 ; the 2 timers give one interrupt
        ORI.B     #$40,vACR(A0)                 ; but timer 1 starts again after each period
        MOVE.B    #(1<<ifT1)+(1<<ifT2)+(1<<ifCA1),vIFR(A0) ; clear old interrupts
        MOVE.B    #$80+(1<<ifT1)+(1<<ifT2)+(1<<ifCA1),vIER(A0) ; the 3 interrupts on
        MOVEQ     #0,D3                         ; vertical retraces
        MOVEQ     #0,D4                         ; interrupts of timer 1
        MOVEQ     #0,D5                         ; interrupts of timer 2
        MOVE.B    #$FF,vT1C(A0)
        MOVE.B    #$FF,vT2C(A0)
        MOVE.B    #2,vT1CH(A0)                  ; timer 1: 767 pulses, almost 1 ms
        MOVE.B    #$3F,vT2CH(A0)                ; timer 2: 16383 pulses, 21 ms
        MOVE.L    #$F0000,D0                    ; time limit
        MOVE.W    #$2000,SR                     ; permit all interrupts
VIATest.wait1:
        CMPI.W    #10,D3
        BEQ.S     VIATest.counted1
        SUBQ.L    #1,D0
        BNE.S     VIATest.wait1
VIATest.counted1:
        MOVE.W    #$2700,SR
        MOVEQ     #1,D6
        TST.W     D3
        BEQ.W     VIATest.Int1Exit
        MOVEQ     #2,D6                         ; step 2
        CMPI.W    #10,D3
        BNE.W     VIATest.Int1Exit
        MOVEQ     #3,D6                         ; step 3
        TST.W     D4
        BEQ.W     VIATest.Int1Exit
        MOVEQ     #4,D6                         ; step 4
        CMPI.W    #128,D4
        BMI.W     VIATest.Int1Exit
        MOVEQ     #5,D6                         ; step 5
        CMPI.W    #208,D4
        BPL.W     VIATest.Int1Exit
        MOVEQ     #6,D6                         ; step 6
        TST.W     D5
        BEQ.W     VIATest.Int1Exit
        MOVEQ     #7,D6                         ; step 7
        CMPI.W    #1,D5
        BNE.W     VIATest.Int1Exit
        MOVEQ     #8,D6                         ; step 8
        MOVEQ     #-1,D0
VIATest.running1:
        TST.B     vT1C(A0)                      ; the low byte must not stay 0
        DBNE      D0,VIATest.running1
        BEQ.W     VIATest.Int1Exit
        MOVEQ     #9,D6                         ; step 9
        MOVEQ     #-1,D0
VIATest.running2:
        TST.B     vT2C(A0)
        DBNE      D0,VIATest.running2
        BEQ.S     VIATest.Int1Exit
        ; Part 2: timer 1 gives only one interrupt.
        ANDI.B    #$1F,vACR(A0)
        MOVE.B    #(1<<ifT1)+(1<<ifT2)+(1<<ifCA1),vIFR(A0)
        MOVE.B    #$80+(1<<ifT1)+(1<<ifT2)+(1<<ifCA1),vIER(A0)
        MOVEQ     #0,D3
        MOVEQ     #0,D4
        MOVEQ     #0,D5
        MOVE.B    #$FF,vT1C(A0)
        MOVE.B    #$FF,vT2C(A0)
        MOVE.B    #4,vT1CH(A0)                  ; 1279 pulses
        MOVE.B    #$1F,vT2CH(A0)                ; 8191 pulses
        MOVE.L    #$F0000,D0
        MOVE.W    #$2000,SR
VIATest.wait2:
        CMPI.W    #10,D3
        BEQ.S     VIATest.counted2
        SUBQ.L    #1,D0
        BNE.S     VIATest.wait2
VIATest.counted2:
        MOVE.W    #$2700,SR
        MOVEQ     #$A,D6                        ; step 10
        TST.W     D3
        BEQ.S     VIATest.Int1Exit
        MOVEQ     #$B,D6                        ; step 11
        TST.W     D4
        BEQ.S     VIATest.Int1Exit
        MOVEQ     #$C,D6                        ; step 12
        CMPI.W    #1,D4
        BNE.S     VIATest.Int1Exit
        MOVEQ     #$D,D6                        ; step 13
        TST.W     D5
        BEQ.S     VIATest.Int1Exit
        MOVEQ     #$E,D6                        ; step 14
        CMPI.W    #1,D5
        BNE.S     VIATest.Int1Exit
        MOVEQ     #$F,D6                        ; step 15
        MOVEQ     #-1,D0
VIATest.running3:
        TST.B     vT2C(A0)
        DBNE      D0,VIATest.running3
        BEQ.S     VIATest.Int1Exit
        CLR.W     D6                            ; no error
VIATest.Int1Exit:
        MOVE.W    #$2700,SR
        MOVEA.L   #VBase,A0
        MOVE.B    #(1<<ifT1)+(1<<ifT2),vIER(A0) ; the interrupts of the timers off
        MOVE.W    #$2300,SR
        MOVEA.W   #AutoInt1,A2
        MOVE.L    (SP)+,(A2)
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; LocalVIA1Int                                                                              $03F124
;
; The interrupt handler of VIATest. It clears the interrupts and counts them. One call can count
; more than one.
;
; Out:   D3.W  one more after a vertical retrace
;        D4.W  one more after timer 1
;        D5.W  one more after timer 2
; Uses:  D2-D5, A0
; Name:  Apple, USTNonCritTsts.a:1396
; Apple: OS/StartMgr/USTNonCritTsts.a:1396-1424
;---------------------------------------------------------------------------------------------------
LocalVIA1Int:
        MOVEA.L   #VBase,A0
        MOVE.B    vIFR(A0),D2
        MOVE.B    D2,vIFR(A0)                   ; a 1 clears the interrupt
        BTST      #ifCA1,D2
        BEQ.S     LocalVIA1Int.timer1
        ADDQ.W    #1,D3
LocalVIA1Int.timer1:
        BTST      #ifT1,D2
        BEQ.S     LocalVIA1Int.timer2
        ADDQ.W    #1,D4
LocalVIA1Int.timer2:
        BTST      #ifT2,D2
        BEQ.S     LocalVIA1Int.exit
        ADDQ.W    #1,D5
LocalVIA1Int.exit:
        RTE

;---------------------------------------------------------------------------------------------------
; TestSCSI                                                                                  $03F14C
;
; Test 5 of the burn-in: the lines of the SCSI chip. The test sets one line at a time in the command
; register. It reads the bit back there, and in one of the 2 status registers.
;
; In:    A6 is the return address.
; Out:   D6.L is 0, or the step that failed. An odd step reads the command register, an even step a
;        status register:
;        1, 2   RST, the reset
;        3, 4   ACK
;        5, 6   BSY
;        7, 8   SEL
;        9, 10  ATN
; Uses:  D0, D1, D6, A0, A1
; Apple: OS/StartMgr/USTNonCritTsts.a:1444-1528.
;---------------------------------------------------------------------------------------------------
TestSCSI:
        LEA       MacSCSIBase,A0
        MOVEA.L   A0,A1
        ADDQ.L    #1,A1                         ; the addresses for a write are odd
        MOVE.B    #$80,sICR(A1)                 ; set RST
        MOVEQ     #0,D0
        MOVE.B    D0,sICR(A1)                   ; clear it
        TST.B     sRESET(A0)                    ; clear the interrupt of the reset
        MOVEQ     #1,D6                         ; step 1
        MOVE.B    #$80,sICR(A1)
        MOVE.B    sICR(A0),D1
        CMPI.B    #$80,D1
        BNE.W     TestSCSI.TestExit
        ADDQ.W    #1,D6                         ; step 2
        MOVE.B    sCSR(A0),D1
        ANDI.B    #$80,D1
        CMPI.B    #$80,D1
        BNE.W     TestSCSI.TestExit
        CLR.B     sICR(A1)                      ; clear RST
        ADDQ.W    #1,D6                         ; step 3
        MOVE.L    A0,-(SP)
        LEA       VBase,A0
        TST.B     vIER(A0)                      ; a delay
        TST.B     vIFR(A0)
        MOVEA.L   (SP)+,A0
        MOVE.B    #$10,sICR(A1)                 ; set ACK
        MOVE.B    sICR(A0),D1
        CMPI.B    #$10,D1
        BNE.S     TestSCSI.TestExit
        ADDQ.W    #1,D6                         ; step 4
        MOVE.B    sBSR(A0),D1
        ANDI.B    #1,D1
        CMPI.B    #1,D1
        BNE.S     TestSCSI.TestExit
        ADDQ.W    #1,D6                         ; step 5
        MOVE.B    #8,sICR(A1)                   ; set BSY
        MOVE.B    sICR(A0),D1
        CMPI.B    #8,D1
        BNE.S     TestSCSI.TestExit
        ADDQ.W    #1,D6                         ; step 6
        MOVE.B    sCSR(A0),D1
        ANDI.B    #$40,D1
        CMPI.B    #$40,D1
        BNE.S     TestSCSI.TestExit
        ADDQ.W    #1,D6                         ; step 7
        MOVE.B    #4,sICR(A1)                   ; set SEL
        MOVE.B    sICR(A0),D1
        CMPI.B    #4,D1
        BNE.S     TestSCSI.TestExit
        ADDQ.W    #1,D6                         ; step 8
        MOVE.B    sCSR(A0),D1
        ANDI.B    #2,D1
        CMPI.B    #2,D1
        BNE.S     TestSCSI.TestExit
        ADDQ.W    #1,D6                         ; step 9
        MOVE.B    #2,sICR(A1)                   ; set ATN
        MOVE.B    sICR(A0),D1
        CMPI.B    #2,D1
        BNE.S     TestSCSI.TestExit
        ADDQ.W    #1,D6                         ; step 10
        MOVE.B    sBSR(A0),D1
        ANDI.B    #2,D1
        CMPI.B    #2,D1
        BNE.S     TestSCSI.TestExit
        MOVEQ     #0,D6                         ; no error. The line ATN stays set
TestSCSI.TestExit:
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; PramTest                                                                                  $03F22E
;
; Test 7 of the burn-in: the 256 bytes of the parameter RAM. The test keeps the bytes on the stack,
; writes $A5 to each one, reads it back, and then restores all bytes. If the power fails during the
; test, the data of the burn-in is lost. The later form in Apple's source has 2 copies of it. The
; low word of D5 is the value, and the high word is the number of passes less 1. This number is 0,
; thus there is only one pass. For more passes, the code rotates the value.
;
; In:    A6 is the return address.
; Out:   D6.L is 0, or the address, the correct byte and the incorrect byte in the low 3 bytes.
; Uses:  D0-D6, A0, A2, A3, A5, A6
; Apple: OS/StartMgr/USTNonCritTsts.a:1920-2035 has the same purpose (PramTest).
;---------------------------------------------------------------------------------------------------
PramTest:
        MOVEA.L   A6,A2
        MOVEQ     #0,D5
PramTest.save:
        CMPI.W    #256,D5
        BEQ.S     PramTest.saved
        MOVE.L    D5,D1
        ADDI.W    #1,D5
        LEA       PramTest.saveByte(PC),A6
        JMP       BIRdXByte(PC)
PramTest.saveByte:
        MOVE.B    D2,-(SP)                      ; uses 2 bytes of the stack
        BRA.S     PramTest.save
PramTest.saved:
        LEA       PramTest.pattern(PC),A6       ; removes the write protection
        JMP       ClkWpOff.L
PramTest.pattern:
        MOVE.B    #$A5,D2
        MOVE.L    #$A50000,D5                   ; the value in the high word, and 0 in the low word: 1 pass
PramTest.pass:
        SWAP      D5                            ; the value is now in the low word
        MOVEQ     #0,D6                         ; the address
PramTest.address:
        CMPI.W    #256,D6
        BEQ.S     PramTest.passDone
        MOVE.L    D6,D1
        LEA       PramTest.written(PC),A6
        JMP       BIWrXByte(PC)
PramTest.written:
        MOVE.L    D6,D1
        LEA       PramTest.readBack(PC),A6
        JMP       BIRdXByte(PC)
PramTest.readBack:
        ADDI.W    #1,D6
        CMP.B     D2,D5                         ; the correct byte?
        BEQ.S     PramTest.address
        SUBI.B    #1,D6                         ; the address of the bad byte
        ROL.W     #8,D6
        MOVE.B    D5,D6
        ROL.L     #8,D6
        MOVE.B    D2,D6
        BRA.S     PramTest.restoreAll
PramTest.passDone:
        ROR.B     #1,D5                         ; the value for the next pass
        MOVE.B    D5,D2
        SWAP      D5                            ; the number of passes is now in the low word
        DBF       D5,PramTest.pass
        MOVEQ     #0,D6                         ; no error
PramTest.restoreAll:
        MOVE.L    #$FF,D5                       ; the last byte is on the top of the stack
PramTest.restoreByte:
        MOVE.B    (SP)+,D2
        MOVE.L    D5,D1
        LEA       PramTest.restored(PC),A6
        JMP       BIWrXByte(PC)
PramTest.restored:
        SUBI.W    #1,D5
        BPL.S     PramTest.restoreByte
        JMP       (A2)

;---------------------------------------------------------------------------------------------------
; TestSWIM                                                                                  $03F2B8
;
; Test 8 of the burn-in: the registers of the disk chip. The SWIM has the registers of the IWM and a
; second set, with the name ISM in Apple's files. A sequence of 4 writes to the mode register, with
; bit 6 = 1, 0, 1, 1, selects this set. An IWM does not know it. The test examines the phase
; register, the 16 parameter bytes, the setup register and the mode register. It puts the old values
; back, but not that of the phase register, which keeps $F0.
;
; In:    A6 is the return address.
; Out:   D6.L is 0, or an error code. The byte after the code is the value that the chip gave, and
;        the low byte is the correct one:
;        $FFFFFFFE   there is no SWIM
;        $01xx00yy   phase register
;        $02xx00yy   counter of the parameter bytes
;        $03xx00yy   a data line of the parameter bytes
;        $04xx00yy   a parameter byte
;        $05xx00yy   setup register
;        $06xx0000   mode register: a bit does not become 0
;        $07xx00yy   mode register: a bit does not become 1
;        $08xx01yy   mode register: the old value does not come back. After an error of
;                    code 6 or 7, the low word also has the bits of that error
; Uses:  D0-D4, D6, A0-A2, A5
; Apple: OS/StartMgr/USTNonCritTsts.a:2280-2472, 2586-2777, 2821-2823.
;---------------------------------------------------------------------------------------------------
TestSWIM:
        MOVE.W    SR,-(SP)
        ORI.W     #$300,SR                      ; no interrupts from the VIA or the SCC
        LEA       DBase,A0
        LEA       VBase,A2
        ADDA.W    #vBufA,A2                     ; an access to the VIA is the delay for the chip
        TST.B     intDrive(A0)
        TST.B     q7L(A0)
        TST.B     mtrOff(A0)
        TST.B     q6H(A0)
        MOVEQ     #$5F,D0                       ; the IWM mode $1F, with bit 6
        MOVE.B    D0,q7H(A0)                    ; 1
        MOVE.B    #$1F,q7H(A0)                  ; 0
        MOVE.B    D0,q7H(A0)                    ; 1
        MOVE.B    D0,q7H(A0)                    ; 1: a SWIM now has the ISM registers
        ; A SWIM gives back 3 different values of the phase register.
        MOVEQ     #$F5-256,D0
        MOVE.B    D0,wPhase(A0)
        CMP.B     rPhase(A0),D0
        BNE.W     TestSWIM.NoSWIMChip
        MOVEQ     #$F6-256,D0
        MOVE.B    D0,wPhase(A0)
        CMP.B     rPhase(A0),D0
        BNE.W     TestSWIM.NoSWIMChip
        MOVEQ     #$F7-256,D0
        MOVE.B    D0,wPhase(A0)
        CMP.B     rPhase(A0),D0
        BNE.W     TestSWIM.NoSWIMChip
        BRA.W     TestSWIM.ISMModeTest
TestSWIM.NoSWIMChip:
        MOVEQ     #-2,D6
        BRA.W     NoSWIM
        ; The phase register: all 16 values.
TestSWIM.ISMModeTest:
        MOVEQ     #0,D6                         ; no error
        LEA       phasedata(PC),A1
        MOVE.W    #16-1,D1
TestSWIM.phaseloop:
        MOVE.B    0(A1,D1.W),wPhase(A0)
        MOVE.B    rPhase(A0),D0
        CMP.B     0(A1,D1.W),D0
        BNE.W     PhaseErr
        DBF       D1,TestSWIM.phaseloop
        ; The parameter bytes. One address gives all 16 of them: a counter in the chip goes to the
        ; next byte after each access.
        LINK.W    A4,#-$10                      ; space for the old bytes
        MOVE.B    rSetup(A0),D4                 ; the old setup register
        CLR.B     wSetup(A0)
        MOVE.B    #swCountReset,wZeroes(A0)
        MOVE.W    #16-1,D1
TestSWIM.savepRAM:
        MOVE.B    (A2),(A2)                     ; a delay
        MOVE.B    rParams(A0),0(SP,D1.W)
        DBF       D1,TestSWIM.savepRAM
        ; The counter: write 16 different bytes, 5 times, and read them.
        LEA       registerdata(PC),A1
        MOVE.W    #4,D2                         ; 5 times
TestSWIM.tryagain:
        MOVE.B    #swCountReset,wZeroes(A0)
        MOVE.W    #16-1,D1
        MOVEQ     #0,D0
TestSWIM.pRAMLoop1:
        MOVE.B    (A2),(A2)
        MOVE.B    0(A1,D1.W),wParams(A0)
        DBF       D1,TestSWIM.pRAMLoop1
        DBF       D2,TestSWIM.tryagain
        LEA       expecteddata(PC),A1
        MOVE.B    #swCountReset,wZeroes(A0)
        MOVEQ     #0,D0
        MOVEQ     #0,D2
        MOVE.W    #16-1,D1
        MOVE.B    (A2),(A2)
TestSWIM.pRAMLoop2:
        MOVE.B    (A2),(A2)                     ; compare the 16 bytes
        MOVE.B    rParams(A0),D0
        CMP.B     0(A1,D1.W),D0
        BNE.W     pRegCntErr
        DBNE      D1,TestSWIM.pRAMLoop2         ; the same as DBF, because Z is 1 here
        ; The data lines: write one value with one 1 bit to all 16 bytes, for each of the 8 bits.
        MOVEQ     #0,D0
        MOVEQ     #8-1,D2
        MOVEQ     #1,D3                         ; bit 0
TestSWIM.pRAMDataTest:
        MOVE.B    #swCountReset,wZeroes(A0)     ; the next data bit
        MOVE.W    #16-1,D1
TestSWIM.pRAMLoop3:
        MOVE.B    (A2),(A2)                     ; write the next byte
        MOVE.B    D3,wParams(A0)
        DBF       D1,TestSWIM.pRAMLoop3
        MOVE.B    #swCountReset,wZeroes(A0)
        MOVE.W    #16-1,D1
TestSWIM.pRAMLoop4:
        MOVE.B    (A2),(A2)                     ; read the next byte
        MOVE.B    rParams(A0),D0
        CMP.B     D3,D0
        BNE.W     pRAMDataErr
        DBF       D1,TestSWIM.pRAMLoop4
        ROL.W     #1,D3
        DBF       D2,TestSWIM.pRAMDataTest
        ; The same with all 256 values.
        MOVEQ     #0,D0
        MOVE.L    #$FF,D2
TestSWIM.ISMpRAMTest:
        MOVE.B    #swCountReset,wZeroes(A0)     ; the next value
        MOVE.W    #16-1,D1
TestSWIM.pRAMLoop5:
        MOVE.B    (A2),(A2)                     ; write the next byte
        MOVE.B    D2,wParams(A0)
        DBF       D1,TestSWIM.pRAMLoop5
        MOVE.B    #swCountReset,wZeroes(A0)
        MOVE.W    #16-1,D1
TestSWIM.pRAMLoop6:
        MOVE.B    (A2),(A2)                     ; read the next byte
        MOVE.B    rParams(A0),D0
        CMP.B     D2,D0
        BNE.W     ISMpRAMErr
        DBF       D1,TestSWIM.pRAMLoop6
        DBF       D2,TestSWIM.ISMpRAMTest
        LEA       SetupRegTest(PC),A5           ; continue there after the restore
        JMP       RestorePRAM(PC)

;---------------------------------------------------------------------------------------------------
; SetupRegTest                                                                              $03F42E
;
; A part of TestSWIM: tests each bit of the setup register, and then each bit of the mode register.
; The mode register has one address to set bits and one to clear bits. Bit 6 must stay 1, because it
; keeps the ISM registers.
;
; In:    A0.L  DBase
; Out:   D3.B  the old mode register
;        D6.L  an error code, or no change
; Uses:  D0-D3, D6
; Name:  Apple, USTNonCritTsts.a:2586
; Apple: OS/StartMgr/USTNonCritTsts.a:2586-2629, 2634-2645, 2664-2707
;---------------------------------------------------------------------------------------------------
SetupRegTest:
        MOVE.B    rSetup(A0),D3
        MOVE.W    #8-1,D1
        MOVEQ     #1,D2                         ; bit 0
SetupRegTest.SetupLoop:
        MOVE.B    D2,wSetup(A0)
        MOVE.B    rSetup(A0),D0
        CMP.B     D2,D0
        BNE.W     SetupErr
        ROL.W     #1,D2
        DBF       D1,SetupRegTest.SetupLoop
        MOVE.B    D3,wSetup(A0)                 ; the old value
        MOVE.B    rStatus(A0),D3                ; the old mode
        MOVE.W    #7,D1                         ; bit 7 first
        MOVE.B    #swKeepISM,wZeroes(A0)
        MOVE.B    rStatus(A0),D0
        ANDI.B    #swKeepISM,D0
        BNE.W     WrZeroErr                     ; a bit is not 0
SetupRegTest.NextBitLoop:
        MOVEQ     #0,D2
        BSET      D1,D2
        MOVE.B    D2,wOnes(A0)
        MOVE.B    rStatus(A0),D0
        BTST      D1,D0
        BEQ.W     ModeBitErr                    ; the bit is not 1
        CMPI.B    #6,D1                         ; do not clear bit 6
        BEQ.S     SetupRegTest.SkipBit6
        MOVE.B    D2,wZeroes(A0)
        MOVE.B    rStatus(A0),D0
        ANDI.B    #swKeepISM,D0
        BNE.W     WrZeroErr
SetupRegTest.SkipBit6:
        DBF       D1,SetupRegTest.NextBitLoop   ; count the bits
        JMP       RestoreModeReg(PC)
RestorePRAM:
        ; A part of TestSWIM: writes the old parameter bytes and the setup register back, and
        ; removes the space on the stack. In: A5 is the address to continue at, A4 the frame, D4.B
        ; the old setup register.
        MOVE.B    #swCountReset,wZeroes(A0)
        MOVE.W    #16-1,D1
SetupRegTest.restoreParamRAM:
        MOVE.B    (A2),(A2)
        MOVE.B    0(SP,D1.W),wParams(A0)
        DBF       D1,SetupRegTest.restoreParamRAM
        MOVE.B    D4,wSetup(A0)
        UNLK      A4
        JMP       (A5)
PhaseErr:
        ; The error exits of TestSWIM. Each one makes the error code: the code and the value of the
        ; chip in the high word, and the correct value in the low word.
        MOVE.B    rPhase(A0),D6                 ; reads the register again
        ORI.W     #$100,D6
        SWAP      D6
        OR.B      0(A1,D1.W),D6
        BRA.W     testdone
pRegCntErr:
        MOVE.B    0(A1,D1.W),D2
        MOVE.B    D0,D6
        ORI.W     #$200,D6
        SWAP      D6
        OR.W      D2,D6
        LEA       testdone(PC),A5               ; after the restore of the parameter bytes
        JMP       RestorePRAM(PC)
pRAMDataErr:
        MOVE.B    D0,D6
        ORI.W     #$300,D6
        SWAP      D6
        OR.W      D3,D6
        LEA       testdone(PC),A5
        JMP       RestorePRAM(PC)
ISMpRAMErr:
        MOVE.B    D0,D6
        ORI.W     #$400,D6
        SWAP      D6
        OR.W      D2,D6
        LEA       testdone(PC),A5
        JMP       RestorePRAM(PC)

;---------------------------------------------------------------------------------------------------
; SetupErr                                                                                  $03F504
;
; An error exit of TestSWIM, for the setup register.
;
; In:    D0.B  the value of the chip
;        D2.W  the correct value
;        D3.B  the old value
; Out:   D6.L  $05xx00yy
; Uses:  D6
; Name:  Apple, USTNonCritTsts.a:2719
; Apple: OS/StartMgr/USTNonCritTsts.a:2719-2725
;---------------------------------------------------------------------------------------------------
SetupErr:
        MOVE.B    D0,D6
        ORI.W     #$500,D6
        SWAP      D6
        OR.W      D2,D6
        MOVE.B    D3,wSetup(A0)
        JMP       testdone(PC)

;---------------------------------------------------------------------------------------------------
; WrZeroErr                                                                                 $03F516
;
; An error exit of TestSWIM: a bit of the mode register does not become 0.
;
; In:    D0.B  the value of the chip, without bit 6
; Out:   D6.L  $06xx0000
; Uses:  D1, D2, D6
; Name:  Apple, USTNonCritTsts.a:2728
; Apple: OS/StartMgr/USTNonCritTsts.a:2728-2733
;---------------------------------------------------------------------------------------------------
WrZeroErr:
        MOVE.B    D0,D6
        ORI.W     #$600,D6
        SWAP      D6
        ORI.W     #0,D6                         ; no effect
        JMP       RestoreModeReg(PC)

;---------------------------------------------------------------------------------------------------
; ModeBitErr                                                                                $03F526
;
; An error exit of TestSWIM: a bit of the mode register does not become 1.
;
; In:    D0.B  the value of the chip
;        D2.W  the bit
; Out:   D6.L  $07xx00yy
; Uses:  D1, D2, D6
; Name:  Apple, USTNonCritTsts.a:2736
; Apple: OS/StartMgr/USTNonCritTsts.a:2736-2741
;---------------------------------------------------------------------------------------------------
ModeBitErr:
        MOVE.B    D0,D6
        ORI.W     #$700,D6
        SWAP      D6
        OR.W      D2,D6
        JMP       RestoreModeReg(PC)

;---------------------------------------------------------------------------------------------------
; StatusRegErr                                                                              $03F534
;
; An error exit of TestSWIM: the old value of the mode register does not come back.
;
; In:    D3.B  the old value. The high byte is 1, from the test of the data lines
; Out:   D6.L  $08xx01yy. After WrZeroErr or ModeBitErr, the low word also
;              has the bits of that error
; Uses:  D6
; Name:  Apple, USTNonCritTsts.a:2744
; Apple: OS/StartMgr/USTNonCritTsts.a:2744-2749
;---------------------------------------------------------------------------------------------------
StatusRegErr:
        MOVE.B    rStatus(A0),D6
        ORI.W     #$800,D6
        SWAP      D6
        OR.W      D3,D6
        JMP       testdone(PC)

;---------------------------------------------------------------------------------------------------
; RestoreModeReg                                                                            $03F544
;
; The end of TestSWIM: sets the bits of the old mode register, selects the IWM registers again, and
; returns to A6.
;
; In:    A0.L  DBase
;        D3.B  the old mode register
;        D6.L  0 or an error code
;        A6.L  the return address of TestSWIM
;        (SP).W  the old status register
; Out:   D6.L  the same, or $08xx01yy from StatusRegErr
; Uses:  D1, D2, D6, SR
; Name:  Apple, USTNonCritTsts.a:2752
; Apple: OS/StartMgr/USTNonCritTsts.a:2752-2777
;---------------------------------------------------------------------------------------------------
RestoreModeReg:
        MOVE.W    #8-1,D1
RestoreModeReg.ModeBitLoop:
        MOVEQ     #0,D2
        BTST      D1,D3
        BEQ.S     RestoreModeReg.ignoreBit      ; the bit was 0
        BSET      D1,D2
        MOVE.B    D2,wOnes(A0)
RestoreModeReg.ignoreBit:
        DBF       D1,RestoreModeReg.ModeBitLoop ; count the bits
        CMP.B     rStatus(A0),D3
        BNE.S     StatusRegErr
testdone:
        MOVE.B    #swToIWM,wZeroes(A0)
NoSWIM:
        TST.B     q7L(A0)
        TST.B     q6L(A0)
        MOVE.W    (SP)+,SR
        JMP       (A6)
phasedata:
        ; The values for the phase register. The loops read the 3 tables from the last byte to the
        ; first.
        DC.B      $F0,$F1,$F2,$F3,$F4,$F5,$F6,$F7,$F8,$F9,$FA,$FB,$FC,$FD,$FE,$FF
registerdata:
        ; The values for the 16 parameter bytes.
        DC.B      $FF,$EE,$DD,$CC,$BB,$AA,$99,$88,$77,$66,$55,$44,$33,$22,$11,$00
expecteddata:
        ; What the chip gives back for them. Only $EC is different: this test wants 0 in bit 1 of
        ; this byte, but the tests after it want 0 and 1 there. The reason is not known.
        DC.B      $FF,$EC,$DD,$CC,$BB,$AA,$99,$88,$77,$66,$55,$44,$33,$22,$11,$00

;---------------------------------------------------------------------------------------------------
; BIRdClkByte                                                                               $03F5A0
;
; Reads one byte from the clock chip, the high bit first. The chip gives the next bit after the
; clock line goes from 1 to 0. BIRdXByte calls it.
;
; In:    A0  the VIA
;        A6  the return address
; Out:   D2.B  the byte
; Uses:  D0-D3
; Name:  ours. ReadFrClk of Apple (ClockPRAMPrimitives.a:612) has other code
;---------------------------------------------------------------------------------------------------
BIRdClkByte:
        MOVEQ     #8-1,D3
        BCLR      #vRTCData,vDIRB(A0)           ; the data line is an input
BIRdClkByte.clockBit:
        MOVE.B    (A0),D0
        BCLR      #vRTCClk,D0
        MOVE.B    D0,(A0)
        BSET      #vRTCClk,D0
        MOVE.B    D0,(A0)
        MOVE.B    (A0),D1
        LSR.B     #1,D1                         ; the data line goes into the X flag
        ROXL.B    #1,D2
        DBF       D3,BIRdClkByte.clockBit
        BSET      #vRTCData,vDIRB(A0)           ; an output again
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; BIWrXByte                                                                                 $03F5C8
;
; Writes one byte to the parameter RAM. WrXByte of the self-test can get only to the last 16 bytes,
; and this routine gets to all 256.
;
; In:    D1.B is the address, D2.B the byte, A6 the return address.
; Out:   D4.W has the sum with this byte.
; Uses:  D0-D2, D4, A0, A5, A6
; Name:  ours (Apple: RTCWrXByte, ClockPRAMPrimitives.a:439-450, other code, the same command)
;---------------------------------------------------------------------------------------------------
BIWrXByte:
        MOVEA.L   A6,A5
        LEA       VBase,A0
        BCLR      #vRTCEnb,(A0)                 ; enable the clock chip
        ANDI.W    #$FF,D2
        ADD.W     D2,D4                         ; a sum, as in WrXByte. The burn-in does not use it
        ; Make the extended command: 0011 1aaa and 0aaa aa00, where the a bits are the address.
        ANDI.W    #$FF,D1
        ROL.W     #3,D1                         ; the 3 high bits are now in the high byte
        ROR.B     #1,D1                         ; the 5 low bits into bits 2 to 6
        ROR.W     #8,D1                         ; the first command byte
        ORI.B     #$38,D1
        LEA       BIWrXByte.writeSecond(PC),A6
        JMP       ClkSendByte.L
BIWrXByte.writeSecond:
        ROR.W     #8,D1
        ANDI.W    #$FF7F,D1
        LEA       BIWrXByte.writeData(PC),A6
        JMP       ClkSendByte.L
BIWrXByte.writeData:
        MOVE.W    D2,D1
        LEA       BIWrXByte.writeDone(PC),A6
        JMP       ClkSendByte.L
BIWrXByte.writeDone:
        LEA       VBase,A0
        BSET      #vRTCEnb,(A0)                 ; the end of the command
        JMP       (A5)

;---------------------------------------------------------------------------------------------------
; BIRdXByte                                                                                 $03F61A
;
; Reads one byte from the parameter RAM. The command is that of BIWrXByte, with bit 7 of its first
; byte set. For an address from $80 on, bit 7 of the second byte is also 1.
;
; In:    D1.W is the address (0 to 255), A6 the return address.
; Out:   D1.W and D2.W are the byte. The high word of D2 does not change, and D1 gets it too.
; Uses:  D0-D3, A0, A3, A6
; Name:  ours (Apple: RTCRdXByte, ClockPRAMPrimitives.a:410-419, other code, the same command)
;---------------------------------------------------------------------------------------------------
BIRdXByte:
        MOVEA.L   A6,A3
        LEA       VBase,A0
        BCLR      #vRTCEnb,(A0)                 ; enable the clock chip
        ROR.W     #5,D1                         ; the 3 high bits in the low byte, the 5 low bits at the top of the high byte
        ANDI.B    #7,D1
        ORI.B     #$B8,D1                       ; 1011 1aaa
        LEA       BIRdXByte.readSecond(PC),A6
        JMP       ClkSendByte.L
BIRdXByte.readSecond:
        ROL.W     #7,D1                         ; the 5 low bits into bits 2 to 6
        LEA       BIRdXByte.readData(PC),A6
        JMP       ClkSendByte.L
BIRdXByte.readData:
        LEA       BIRdXByte.readDone(PC),A6
        JMP       BIRdClkByte(PC)
BIRdXByte.readDone:
        BSET      #vRTCEnb,(A0)                 ; the end of the command
        ANDI.W    #$FF,D2
        MOVE.L    D2,D1
        JMP       (A3)
