; CRITPROC.s
; Tests of the data bus, the ROM and the RAM
; $001CD6-$002068
;
; This introduction is about the 2 files CRITPROC.s and NONCRITPROC.s.
;
; StartTest1 and the Test Manager (TMPROC.s) call the tests of these files.
;
; HOW A TEST RETURNS. A6 has the return address, and each test ends with JMP (A6). The tests before
; SCCResetA do not use the stack, because they can run before the RAM is good. The other tests have
; a stack. The result is in D6: 0 = no error. Other values tell what is bad, for example the bits,
; the address or the step of the test.
;
; NUMBERS. The Test Manager has a number for each test:
;
;     number  routine           at the start
;     -       StartUpROMTest    yes, code 1: the sum of the ROM
;     1       DataBusTest       yes, codes $E and 8: the data bus
;     2       Mod3Test          yes: the first 1 KB of RAM, the screen memory, and at a cold start
;                               the RAM for programs
;     3       AddrLineTest      yes, code 5: address lines of the RAM
;     4       RomTest           no
;     5       RevMod3Test       yes, for the screen memory
;     6       ExtRAMTest        no
;     7       NoTest            no
;     $80     MAPRAMDATATEST    no
;     $81     MAPRAMUNIQTEST    no
;     $82     VRAMDATATEST      yes: data of the screen memory
;     $83     VRAMADDRTEST       yes: address lines of the screen memory
;     $84     SCCRegTest        yes
;     $85     SCCLoopTest       yes, after $86
;     $86     SCCTimerTest      yes
;     $87     VIATest           yes
;     $88     TestSCSI          no
;     $89     TESTASC           yes
;     $8A     PramTest          yes, but it has no test
;
; At the start, an error of $84 to $87 or $89 does not stop the machine. NCERRORHANDLER keeps the
; result in the parameter RAM. After an error of the other tests, the machine shows the sad
; Macintosh, or starts the Test Manager if the test jumper is there.
;
; THE FAST RAM TEST. Mod3Test fills the RAM with 3 patterns, and then makes each long from the long
; below it. An error thus moves up to the end, and a look at the last 3 longs is sufficient.
; RevMod3Test does the same from the top down. ExtRAMTest looks at each long.
;
; THE SCC. SCCResetA sets the clock of the chip and resets it. writescc_NonCrit writes a table of
; registers and values. The tables are after LocalSCCInt. No code of this ROM calls Restore_NonCrit.
;
; FAULTS. ExtRAMTest has a fault.

;---------------------------------------------------------------------------------------------------
; DataBusTest                                                                               $001CD6
;
; Tests the lines of the data bus with the 8 bytes at A0. The routine writes a long with one 1 bit
; and a long with one 0 bit. Then it reads them. The 2 bits move through all 32 positions, 8 times.
; This is test 1 of the Test Manager.
;
; Map:   DATABUSTEST and CRITPROC
; In:    A0    the address of 8 bytes of RAM
;        D6.L  0
;        A6    the return address. The code uses no stack
; Out:   D6.L  a bit mask of the bad data lines, 0 to 15. Zero if all are good
; Uses:  D0-D2, D6
; Apple: OS/StartMgr/STCritTests.a:131-160 (DataBusTest)
;---------------------------------------------------------------------------------------------------
DataBusTest:
CRITPROC:
        MOVEQ     #1,D0                         ; one 1 bit
        MOVEQ     #-2,D1                        ; one 0 bit
        MOVE.W    #$FF,D2                       ; 256 times
DataBusTest.nextBit:
        MOVEM.L   D0-D1,(A0)
        ; The EOR reads the long and keeps only the bad bits in RAM. The OR reads them again and
        ; collects them.
        EOR.L     D0,(A0)
        OR.L      (A0),D6
        EOR.L     D1,4(A0)                      ; the same for the other long
        OR.L      4(A0),D6
        ROL.L     #1,D0                         ; move the 1 bit
        ROL.L     #1,D1                         ; move the 0 bit
        DBF       D2,DataBusTest.nextBit
        ; The 68000 moves a long as 2 words on 16 data lines. Thus bit n and bit n+16 use the same
        ; line, and the 2 halves become one mask.
        MOVE.L    D6,D0
        SWAP      D0
        OR.W      D0,D6
        ANDI.L    #$FFFF,D6
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; StartUpROMTest                                                                            $001D04
;
; Tests the 256 KB of the ROM at each start. It adds all words after the first long. The sum must be
; equal to that first long.
;
; In:    D6.L  0 from the caller
;        A6    the return address. The code uses no stack
; Out:   D6.W  $FFFF if the sum is incorrect. If the sum is good, D6 does not change
; Uses:  D0, D1, D3, D4, D6, A0
; Name:  Apple, STCritTests.a:172
; Apple: OS/StartMgr/STCritTests.a:172-199
;---------------------------------------------------------------------------------------------------
StartUpROMTest:
        MOVEQ     #0,D0                         ; the high word stays 0: each word is an unsigned number
        MOVEQ     #0,D1                         ; the sum
        LEA       MYFIRSTPROC(PC),A0
        MOVE.L    (A0)+,D4                      ; the correct sum
        MOVE.L    #$1FFFE,D3                    ; 131070 words: 256 KB less the first long
StartUpROMTest.ROMLoop:
        MOVE.W    (A0)+,D0
        ADD.L     D0,D1
        SUBQ.L    #1,D3
        BNE.S     StartUpROMTest.ROMLoop
        ; Apple's source keeps these 2 NOPs for use with an emulator.
        NOP
        NOP
        EOR.L     D4,D1                         ; is the sum good?
        BEQ.S     StartUpROMTest.done
        MOVE.W    #-1,D6
StartUpROMTest.done:
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; Mod3Test                                                                                  $001D2A
;
; A fast test of all the RAM from A0 to A1, from the bottom up. This is test 2 of the Test Manager.
; Each long goes through 3 patterns, and each bit is 1 in 2 of them and 0 in one. The routine does
; not look at each long. It makes each long from the long below it, thus an error moves to the end.
; Then it looks only at the last 3 longs.
;
; In:    A0    the start
;        A1    the end plus 1. The length is a number of longs, and not less than 6 longs
;              (USTCritTests.a:143)
;        D6.L  bad bits from before, usually 0
;        A6    the return address. The code uses no stack
; Out:   D6.L  a bit mask of the bad data lines, 0 to 15. Zero if the RAM is good
; Uses:  D0-D6, A2
; Apple: OS/StartMgr/USTCritTests.a:148-289
;---------------------------------------------------------------------------------------------------
Mod3Test:
        MOVEM.L   Mod3Test.Mod3Pat(PC),D0-D5    ; D0-D2 and D3-D5 = the patterns P0, P1, P2
        ; Step 1: fill the RAM with P0, P1, P2 again and again. First blocks of 120 bytes, then
        ;         blocks of 12 bytes.
        MOVEA.L   A0,A2
        SUBA.W    #$78,A1                       ; no more blocks of 120 bytes from here on
        BRA.S     Mod3Test.Fill120Start
Mod3Test.Fill120Loop:
        MOVEM.L   D0-D5,(A2)
        MOVEM.L   D0-D5,$18(A2)
        MOVEM.L   D0-D5,$30(A2)
        MOVEM.L   D0-D5,$48(A2)
        MOVEM.L   D0-D5,$60(A2)
        ADDA.W    #$78,A2
Mod3Test.Fill120Start:
        CMPA.L    A1,A2
        BLE.S     Mod3Test.Fill120Loop
        SUBA.W    #-$6C,A1                      ; no more blocks of 12 bytes from here on
        MOVEQ     #$C,D5
        BRA.S     Mod3Test.Fill12Start
Mod3Test.Fill12Loop:
        MOVEM.L   D0-D2,(A2)
        ADDA.W    D5,A2
Mod3Test.Fill12Start:
        CMPA.L    A1,A2
        BLE.S     Mod3Test.Fill12Loop
        ADDA.W    D5,A1                         ; the end of the area again
        ; Fill the last 0, 1 or 2 longs. D4 becomes the position in the table of the 3 longs that
        ; must be at the end after step 2.
        MOVEQ     #4,D4                         ; no long stays: the end is P1, P2, P0
        CMPA.L    A2,A1
        BEQ.S     Mod3Test.FillDone
        MOVE.L    D0,(A2)+                      ; the first long
        MOVEQ     #8,D4                         ; one long: the end is P2, P0, P1
        CMPA.L    A2,A1
        BEQ.S     Mod3Test.FillDone
        MOVE.L    D1,(A2)+                      ; the second long
        MOVEQ     #0,D4                         ; 2 longs: the end is P0, P1, P2
        ; Step 2, two times. Change each long to the next pattern: P0, P1, P2 becomes P2, P0, P1,
        ; and then P1, P2, P0. Each long gets the exclusive OR with the new value of the long below
        ; it. A bad bit thus goes into the longs above it.
Mod3Test.FillDone:
        MOVEA.L   A0,A2
        MOVE.L    A1,D3
        SUB.L     A0,D3
        SUBQ.L    #4,D3
        MOVEQ     #$3F,D2                       ; the number of bytes in the first, shorter pass
        AND.W     D3,D2
        NEG.W     D2                            ; backward from the end of the loop: 4 bytes of code for each long
        LSR.L     #6,D3                         ; 16 longs for each other pass
        EOR.L     D1,(A2)                       ; the first long has no long below it. First pass: P0 with P1 becomes P2
        ADDI.L    #-1,D5                        ; Apple's comment: this puts 1 on each data line that nothing drives (USTCritTests.a:206)
        JMP       Mod3Test.passEnd(PC,D2.W)
Mod3Test.shift1:
        MOVE.L    (A2)+,D2
        EOR.L     D2,(A2)
        MOVE.L    (A2)+,D2
        EOR.L     D2,(A2)
        MOVE.L    (A2)+,D2
        EOR.L     D2,(A2)
        MOVE.L    (A2)+,D2
        EOR.L     D2,(A2)
        MOVE.L    (A2)+,D2
        EOR.L     D2,(A2)
        MOVE.L    (A2)+,D2
        EOR.L     D2,(A2)
        MOVE.L    (A2)+,D2
        EOR.L     D2,(A2)
        MOVE.L    (A2)+,D2
        EOR.L     D2,(A2)
        MOVE.L    (A2)+,D2
        EOR.L     D2,(A2)
        MOVE.L    (A2)+,D2
        EOR.L     D2,(A2)
        MOVE.L    (A2)+,D2
        EOR.L     D2,(A2)
        MOVE.L    (A2)+,D2
        EOR.L     D2,(A2)
        MOVE.L    (A2)+,D2
        EOR.L     D2,(A2)
        MOVE.L    (A2)+,D2
        EOR.L     D2,(A2)
        MOVE.L    (A2)+,D2
        EOR.L     D2,(A2)
        MOVE.L    (A2)+,D2
        EOR.L     D2,(A2)
Mod3Test.passEnd:
        DBF       D3,Mod3Test.shift1
        SUBI.L    #$10000,D3                    ; DBF counts only 16 bits
        BPL.S     Mod3Test.shift1
        CMP.L     D0,D1                         ; D1 = P0 only after the second pass
        BEQ.S     Mod3Test.compare              ; the 2 passes are done
        MOVE.L    D0,D1                         ; second pass: P2 with P0 becomes P1
        BRA.S     Mod3Test.FillDone
        ; Step 3. Compare the last 3 longs with the table.
Mod3Test.compare:
        MOVEM.L   -$C(A1),D0-D2                 ; the last 3 longs
        MOVEM.L   Mod3Test.Mod3Pat(PC,D4.W),D3-D5
        EOR.L     D3,D0                         ; keep only the bad bits
        EOR.L     D4,D1
        EOR.L     D5,D2
        OR.L      D2,D0                         ; collect them
        OR.L      D1,D0
        OR.L      D0,D6
        ; The 68000 has 16 data lines. Put the 2 halves together in one mask.
        SWAP      D0
        OR.W      D0,D6
        ANDI.L    #$FFFF,D6
        JMP       (A6)
Mod3Test.Mod3Pat:
        DC.L      $6DB6DB6D,$B6DB6DB6,$DB6DB6DB ; P0, P1, P2: the bits 011 again and again
        DC.L      $6DB6DB6D                     ; P0 again, because the 3 longs can start at P1 or P2
        DC.L      $B6DB6DB6                     ; P1 again
        DC.L      $DB6DB6DB                     ; P2 again, for D5

;---------------------------------------------------------------------------------------------------
; RevMod3Test                                                                               $001E2E
;
; The same test as Mod3Test, but from the top down. It thus finds an error that goes to a lower
; address. This is test 5 of the Test Manager.
;
; In:    A0    the start
;        A1    the end plus 1. The length is a number of longs, and not less than 6 longs
;        D6.L  bad bits from before, usually 0
;        A6    the return address. The code uses no stack
; Out:   D6.L  a bit mask of the bad data lines, 0 to 15. Zero if the RAM is good
; Uses:  D0-D6, A2
; Apple: OS/StartMgr/USTCritTests.a:365-499 (RevMod3Test, there also for parity RAM)
;---------------------------------------------------------------------------------------------------
RevMod3Test:
        MOVEM.L   RevMod3Test.RevMod3Pat(PC),D0-D5 ; D0-D2 and D3-D5 = the patterns P0, P1, P2
        ; Step 1: fill the RAM from the top down. The last long is P2.
        MOVEA.L   A1,A2
        ADDA.W    #$78,A0                       ; no more blocks of 120 bytes below this address
        BRA.S     RevMod3Test.Fill120Start
RevMod3Test.Fill120Loop:
        MOVEM.L   D0-D5,-(A2)
        MOVEM.L   D0-D5,-(A2)
        MOVEM.L   D0-D5,-(A2)
        MOVEM.L   D0-D5,-(A2)
        MOVEM.L   D0-D5,-(A2)
RevMod3Test.Fill120Start:
        CMPA.L    A2,A0
        BLE.S     RevMod3Test.Fill120Loop
        ADDA.W    #-$6C,A0                      ; no more blocks of 12 bytes below this address
        BRA.S     RevMod3Test.Fill12Start
RevMod3Test.Fill12Loop:
        MOVEM.L   D0-D2,-(A2)
RevMod3Test.Fill12Start:
        CMPA.L    A2,A0
        BLE.S     RevMod3Test.Fill12Loop
        SUBA.W    #$C,A0                        ; the start of the area again
        ; Fill the first 0, 1 or 2 longs. D4 becomes the position in the table of the 3 longs that
        ; must be at the start after step 2.
        MOVEQ     #8,D4                         ; no long stays: the start is P2, P0, P1
        CMPA.L    A2,A0
        BEQ.S     RevMod3Test.FillDone
        MOVE.L    D2,-(A2)
        MOVEQ     #4,D4                         ; one long: the start is P1, P2, P0
        CMPA.L    A2,A0
        BEQ.S     RevMod3Test.FillDone
        MOVE.L    D1,-(A2)
        MOVEQ     #0,D4                         ; 2 longs: the start is P0, P1, P2
        ; Step 2, two times. Each long gets the exclusive OR with the new value of the long above
        ; it: P0, P1, P2 becomes P1, P2, P0, and then P2, P0, P1.
RevMod3Test.FillDone:
        MOVEA.L   A1,A2
        SUBQ.L    #4,A2                         ; the last long
        MOVE.L    A2,D3
        SUB.L     A0,D3
        MOVEQ     #$3F,D0                       ; the number of bytes in the first, shorter pass
        AND.W     D3,D0
        NEG.W     D0                            ; backward from the end of the loop
        LSR.L     #6,D3                         ; 16 longs for each other pass
        EOR.L     D1,(A2)                       ; first pass: P2 with P1 becomes P0
        ADDI.L    #-1,D5                        ; as in Mod3Test: 1 on each data line that nothing drives
        JMP       RevMod3Test.passEnd(PC,D0.W)
RevMod3Test.change:
        MOVE.L    (A2),D0
        EOR.L     D0,-(A2)
        MOVE.L    (A2),D0
        EOR.L     D0,-(A2)
        MOVE.L    (A2),D0
        EOR.L     D0,-(A2)
        MOVE.L    (A2),D0
        EOR.L     D0,-(A2)
        MOVE.L    (A2),D0
        EOR.L     D0,-(A2)
        MOVE.L    (A2),D0
        EOR.L     D0,-(A2)
        MOVE.L    (A2),D0
        EOR.L     D0,-(A2)
        MOVE.L    (A2),D0
        EOR.L     D0,-(A2)
        MOVE.L    (A2),D0
        EOR.L     D0,-(A2)
        MOVE.L    (A2),D0
        EOR.L     D0,-(A2)
        MOVE.L    (A2),D0
        EOR.L     D0,-(A2)
        MOVE.L    (A2),D0
        EOR.L     D0,-(A2)
        MOVE.L    (A2),D0
        EOR.L     D0,-(A2)
        MOVE.L    (A2),D0
        EOR.L     D0,-(A2)
        MOVE.L    (A2),D0
        EOR.L     D0,-(A2)
        MOVE.L    (A2),D0
        EOR.L     D0,-(A2)
RevMod3Test.passEnd:
        DBF       D3,RevMod3Test.change
        SUBI.L    #$10000,D3                    ; DBF counts only 16 bits
        BPL.S     RevMod3Test.change
        CMP.L     D2,D1                         ; D1 = P2 only after the second pass
        BEQ.S     RevMod3Test.compare           ; the 2 passes are done
        MOVE.L    D2,D1                         ; second pass: P0 with P2 becomes P1
        BRA.S     RevMod3Test.FillDone
        ; Step 3. Compare the first 3 longs with the table.
RevMod3Test.compare:
        MOVEM.L   (A0),D0-D2
        MOVEM.L   RevMod3Test.RevMod3Pat(PC,D4.W),D3-D5
        EOR.L     D3,D0                         ; keep only the bad bits
        EOR.L     D4,D1
        EOR.L     D5,D2
        OR.L      D2,D0                         ; collect them
        OR.L      D1,D0
        OR.L      D0,D6
        ; The 68000 has 16 data lines. Put the 2 halves together in one mask.
        SWAP      D0
        OR.W      D0,D6
        ANDI.L    #$FFFF,D6
        JMP       (A6)
RevMod3Test.RevMod3Pat:
        DC.L      $6DB6DB6D,$B6DB6DB6,$DB6DB6DB ; P0, P1, P2
        DC.L      $6DB6DB6D                     ; P0 again
        DC.L      $B6DB6DB6                     ; P1 again
        DC.L      $DB6DB6DB                     ; P2 again, for D5

;---------------------------------------------------------------------------------------------------
; RomTest                                                                                   $001F22
;
; Tests the bytes at even addresses and those at odd addresses separately, in the 256 KB of the ROM.
; The Portable has a ROM chip for each of them. The ROM has the 2 sums at ROMByteSums, with space
; for 4. This is test 4 of the Test Manager.
;
; In:    D6.L  0 from the caller
;        A6    the return address. The code uses no stack
; Out:   D6.L  bit 0 = the sum of the even bytes is bad, bit 1 = the sum of the odd bytes is bad.
;              Bits 2 and 3 are for more chips
; Uses:  D0-D6, A0-A2
; Name:  Apple, STCritTests.a:663
; Apple: OS/StartMgr/STCritTests.a:663-767
; Doc:   Developer Note of the Macintosh Portable, chapter 5, the ROM (2 chips of 128 KB)
;---------------------------------------------------------------------------------------------------
RomTest:
        LEA       ROMByteSums.L,A1              ; the 4 sums
        LEA       MYFIRSTPROC(PC),A0
        MOVE.L    (A0)+,D0                      ; do not include the sum of the full ROM
        MOVEA.L   A1,A2
        MOVEQ     #0,D0                         ; D0 = the sum of the even bytes
        MOVEQ     #0,D1                         ; D1 = the sum of the odd bytes
        MOVEQ     #0,D2                         ; D2 and D3 stay 0: no such chips
        MOVEQ     #0,D3
        MOVEQ     #0,D4
        MOVEQ     #0,D5
        ; Add the bytes before the 4 sums.
RomTest.before:
        MOVE.W    (A0)+,D5
        MOVE.B    D5,D4                         ; the odd byte
        ADD.L     D4,D1
        LSR.L     #8,D5
        MOVE.B    D5,D4                         ; the even byte
        ADD.L     D4,D0
        CMPA.L    A0,A1
        BGT.S     RomTest.before
        ; Ignore the 4 sums, and add the remaining bytes of the ROM.
        ADDA.W    #$10,A0                       ; 4 longs
        LEA       $940000,A1                    ; the end of the 256 KB at $900000
RomTest.after:
        MOVE.W    (A0)+,D5
        MOVE.B    D5,D4
        ADD.L     D4,D1
        LSR.L     #8,D5
        MOVE.B    D5,D4
        ADD.L     D4,D0
        CMPA.L    A0,A1
        BGT.S     RomTest.after
        ; Compare with the 4 sums.
        MOVE.L    (A2)+,D4
        EOR.L     D4,D0
        BEQ.S     RomTest.odd
        BSET      #0,D6
RomTest.odd:
        MOVE.L    (A2)+,D4
        EOR.L     D4,D1
        BEQ.S     RomTest.third
        BSET      #1,D6
RomTest.third:
        MOVE.L    (A2)+,D4                      ; must be 0 here
        EOR.L     D4,D2
        BEQ.S     RomTest.fourth
        BSET      #2,D6
RomTest.fourth:
        MOVE.L    (A2)+,D4                      ; must be 0 here
        EOR.L     D4,D3
        BEQ.S     RomTest.done
        BSET      #3,D6
RomTest.done:
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; ExtRAMTest                                                                                $001F90
;
; Tests RAM between 2 addresses fully. It looks at each long before each change, first from the
; bottom up and then from the top down. If the change of one long also changes a different long, the
; next look finds that. This is test 6 of the Test Manager. The start does not use it.
;
; In:    A0    the start
;        A1    the end plus 1. The length must not be 0
;        D6.L  bad bits from before, usually 0
;        A6    the return address. The code uses no stack
; Out:   D6.L  a bit mask of the bad data lines, 0 to 15. Does not change if the RAM is good
; Uses:  D0-D3, D6, A2
; Name:  Apple, STCritTests.a:797
; Apple: OS/StartMgr/STCritTests.a:769-890
;---------------------------------------------------------------------------------------------------
ExtRAMTest:
        MOVEQ     #0,D0
        MOVEQ     #-1,D1                        ; for the exclusive OR: change all bits
        MOVEA.L   A0,A2
        MOVE.L    A1,D2
        SUB.L     A0,D2
        LSR.L     #2,D2                         ; the number of longs
        MOVE.L    D2,D3                         ; a copy for each step
        ; Step 1, up: write zeros.
ExtRAMTest.clear:
        MOVE.L    D0,(A2)+
        SUBQ.L    #1,D2
        BNE.S     ExtRAMTest.clear
        ; Step 2, up: each long must be all zeros. Change it to all ones.
        MOVE.L    D3,D2
        MOVEA.L   A0,A2
ExtRAMTest.up1:
        TST.L     (A2)
        BNE.S     ExtRAMTest.bad
        EOR.L     D1,(A2)+
        SUBQ.L    #1,D2
        BNE.S     ExtRAMTest.up1
        ; Step 3, down: change each long back to zeros. The result is not zero if the long was not
        ; all ones.
        MOVE.L    D3,D2
ExtRAMTest.down1:
        EOR.L     D1,-(A2)
        BNE.S     ExtRAMTest.bad
        SUBQ.L    #1,D2
        BNE.S     ExtRAMTest.down1
        ; Step 4, up: the same as step 2.
        MOVE.L    D3,D2
ExtRAMTest.up2:
        TST.L     (A2)
        BNE.S     ExtRAMTest.bad
        EOR.L     D1,(A2)+
        SUBQ.L    #1,D2
        BNE.S     ExtRAMTest.up2
        ; Step 5, down: the same as step 3.
        MOVE.L    D3,D2
ExtRAMTest.down2:
        EOR.L     D1,-(A2)
        BNE.S     ExtRAMTest.bad
        SUBQ.L    #1,D2
        BNE.S     ExtRAMTest.down2
        ; Step 6, up: only look for zeros.
        MOVE.L    D3,D2
ExtRAMTest.last:
        TST.L     (A2)+
        BNE.S     ExtRAMTest.bad
        SUBQ.L    #1,D2
        BNE.S     ExtRAMTest.last
        JMP       (A6)                          ; all RAM is good
        ; A2 is the address of the bad long. But after step 6, A2 is one long too high, and D6 gets
        ; the bits of the incorrect long. If that long is zero, D6 reports no error. This is an
        ; error in the code.
ExtRAMTest.bad:
        OR.L      (A2),D6
        MOVE.L    D6,D0                         ; make one mask for the 16 data lines
        SWAP      D0
        OR.W      D0,D6
        ANDI.L    #$FFFF,D6
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; AddrLineTest                                                                              $001FEE
;
; Tests the address lines of the RAM with the addresses that are a power of 2: 4, 8, 16 and so on.
; If a line is bad, 2 of these addresses are the same place in RAM. This is test 3 of the Test
; Manager. The highest address of the test is $80000 for a RAM of not more than 1 MB, and $200000
; for a larger one. If A0 is not above it, the routine divides it by 2 one time. The higher lines
; are not in the test.
;
; In:    A0    the end of the RAM
;        A6    the return address. The code uses no stack
; Out:   D6.L  0 = good, or the bits that are different
; Uses:  D0, D5, D6, A2, A3
;---------------------------------------------------------------------------------------------------
AddrLineTest:
        MOVE.L    A0,D0
        LEA       $80000,A2                     ; 512 KB
        CMPI.L    #$100000,D0                   ; more than 1 MB of RAM?
        BLE.S     AddrLineTest.top
        LEA       $200000,A2                    ; 2 MB
        ; A2 = the highest address of the test, a power of 2 below the end of the RAM.
AddrLineTest.top:
        CMPA.L    A2,A0
        BGT.S     AddrLineTest.haveTop
        MOVE.L    A2,D0
        LSR.L     #1,D0
        MOVEA.L   D0,A2
AddrLineTest.haveTop:
        CLR.L     $0000                         ; address 0 gets a 0
        ; Step 2, up: write each power of 2 as a long at the address with the same number: 4 at $4,
        ; 8 at $8 and so on. If a line is bad, 2 of these addresses are the same place in RAM.
        MOVEQ     #4,D5
AddrLineTest.writeUp:
        MOVEA.L   D5,A3
        MOVE.L    D5,(A3)
        LSL.L     #1,D5
        CMP.L     A2,D5
        BLE.S     AddrLineTest.writeUp
        SUBA.L    A3,A3
        MOVE.L    (A3),D0
        BNE.S     AddrLineTest.addrDone         ; address 0 is not 0: a line above it is always 0
        MOVEQ     #4,D5
AddrLineTest.readUp:
        MOVEA.L   D5,A3
        MOVE.L    (A3),D0
        EOR.L     D5,D0
        BNE.S     AddrLineTest.addrDone         ; the bits that are different
        LSL.L     #1,D5
        CMP.L     A2,D5
        BLE.S     AddrLineTest.readUp
        ; Step 3, down: the same writes in the other order. Then an error shows at the other one of
        ; the 2 addresses.
        MOVE.L    A2,D5
        LSL.L     #1,D5
AddrLineTest.writeDown:
        LSR.L     #1,D5
        CMPI.L    #4,D5
        BLT.S     AddrLineTest.checkDown
        MOVEA.L   D5,A3
        MOVE.L    D5,(A3)
        BRA.S     AddrLineTest.writeDown
AddrLineTest.checkDown:
        SUBA.L    A3,A3
        MOVE.L    (A3),D0
        BNE.S     AddrLineTest.addrDone
        MOVEQ     #4,D5
AddrLineTest.readDown:
        MOVEA.L   D5,A3
        MOVE.L    (A3),D0
        EOR.L     D5,D0
        BNE.S     AddrLineTest.addrDone
        LSL.L     #1,D5
        CMP.L     A2,D5
        BLE.S     AddrLineTest.readDown
        MOVEQ     #0,D0                         ; good
AddrLineTest.addrDone:
        MOVE.L    D0,D6
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; NoTest                                                                                    $002064
;
; Test 7 of the Test Manager: no test, always good.
;
; In:    A6    the return address
; Out:   D6.L  0, no error
; Uses:  D6
; Name:  Apple, STCritTests.a:1032
; Apple: OS/StartMgr/STCritTests.a:1032-1034
;---------------------------------------------------------------------------------------------------
NoTest:
        MOVEQ     #0,D6
        JMP       (A6)
