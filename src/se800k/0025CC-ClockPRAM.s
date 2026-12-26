; 0025CC-ClockPRAM.s
; Tests of the RAM and the ROM for the self-test, and _SysBeep (OS/StartMgr/STCritTests.a)
; $0025CC-$0029EA
;
; This file has the tests for StartTest1 and the Test Manager. The trap _SysBeep is at the end. Only
; the first routine, ClkWpOff, is for the clock chip. The Test Manager uses it to write its results.
; The routines of the traps for the clock and the parameter RAM are in 009BD8-SysUtil.s.
;
; THE TESTS. StartTest1 and RamTest call some of them at the start-up. The Test Manager calls each
; test in the table TJump by its number. The start-up does not use tests 4 to 7.
;
;     A0, A1  start of the RAM, and its end plus 1 (Mod3Test, RevMod3Test and ExtRAMTest)
;     A6      the return address, because a test uses no stack
;     D6      the result, 0 = good. If not, it shows the defective parts, usually as a mask
;             of the 16 data lines
;
; SizeMem, test 0, is different: it gives the size of the RAM in D6. For the Test Manager this is an
; error. The tests of the RAM write over the data in it.
;
; THE IDEA OF MOD3TEST. A usual test writes the RAM and compares each long. This one writes 3
; patterns again and again, and the exclusive OR of 2 of them gives the other one. Then each long
; changes the next long, 2 times. A bad bit moves with it to the end of the RAM, thus the test
; compares only the last 3 longs. RevMod3Test does the same from the top down.
;
; FAULTS. SizeMem and ExtRAMTest have faults.

;---------------------------------------------------------------------------------------------------
; ClkWpOff                                                                                  $0025CC
;
; Removes the write protection of the clock chip, and the chip then accepts new bytes. The
; protection stays off after this.
;
; In:    A6  the return address. The code uses no stack
; Out:   none
; Uses:  D0-D2, A0, A5, A6
; Name:  Apple, VectorTable.a:3836. The call is the same in USTTestMgr.a:895
; Apple: OS/IoPrimitives/ClockPRAMPrimitives.a:514-565 has the same 2 bytes, but it also disables
;        interrupts
;---------------------------------------------------------------------------------------------------
ClkWpOff:
        MOVEA.L   A6,A5                         ; A6 is necessary for the calls below
        MOVEQ     #$35,D1                       ; the command for the protection register
        MOVEQ     #$55,D2                       ; bit 7 = 0: no protection
        LEA       VBase,A0
        BCLR      #vRTCEnb,(A0)                 ; enable the clock chip (active low)
        LEA       ClkWpOff.data(PC),A6
        JMP       ClkSendByte(PC)
ClkWpOff.data:
        MOVE.W    D2,D1
        LEA       ClkWpOff.done(PC),A6
        JMP       ClkSendByte(PC)
ClkWpOff.done:
        LEA       VBase,A0
        BSET      #vRTCEnb,(A0)                 ; end of the command
        JMP       (A5)

;---------------------------------------------------------------------------------------------------
; SizeMem                                                                                   $0025FA
;
; Finds the size of the RAM. The SE can have 1, 2, 2.5 or 4 MB, and the table also has 512 KB. The
; routine looks for RAM at each size in turn. The first address without RAM is the size. This is
; also test 0 of the Test Manager.
;
; In:    A6    the return address. The code uses no stack
; Out:   D6.L  the size of the RAM in bytes
; Uses:  D0-D3, D6, A0, A1, A3-A5
; Name:  Apple, STCritTests.a:103. The code there is different
;---------------------------------------------------------------------------------------------------
SizeMem:
        ; There is an error in this code. The Test Manager keeps the address of the test in A5 to do
        ; the test again, but this routine changes A5. The second time, test 0 starts at $002620 and
        ; not here.
        LEA       SizeMemSizes(PC),A0           ; the sizes, in units of 64 KB
        LEA       SizeMemImages(PC),A3          ; where an image of each address can show
SizeMem.nextSize:
        MOVEQ     #0,D0
        MOVE.B    (A0)+,D0
        MOVEA.L   (A3)+,A4
        CMPI.B    #$FF,(A0)                     ; is this the last size?
        BNE.S     SizeMem.probe                 ; no: look for RAM there
        ; The routine does not look for RAM at the last size, because 4 MB is the maximum.
        LSL.L     #8,D0                         ; units of 64 KB to bytes
        LSL.L     #8,D0
        MOVE.L    D0,D6
        BRA.S     SizeMem.done
SizeMem.probe:
        MOVEQ     #0,D6                         ; ProbeRAM changes D6 only if it finds RAM
        LEA       SizeMem.probed(PC),A5
        JMP       ProbeRAM(PC)
SizeMem.probed:
        TST.L     D6
        BNE.S     SizeMem.nextSize              ; there is RAM: try the next size
        MOVE.L    A1,D6                         ; no RAM: this address is the size
SizeMem.done:
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; ProbeRAM                                                                                  $002628
;
; Looks for RAM at one address. It writes 8 different patterns there and reads them back. If the
; pattern also shows at a lower address, the RAM there is only an image of lower RAM. The routine
; does not count an image. One good byte of the 4 is sufficient, thus one bad chip does not hide the
; RAM.
;
; In:    D0.B  the address in units of 64 KB
;        A4    the lower address where an image can show. The routine clears this long
;        A5    the return address. The code uses no stack
; Out:   D6.L  the address, if there is RAM. If not, D6 does not change
;        A1    the address
; Uses:  D0-D3, D6, A1
; Name:  ours
;---------------------------------------------------------------------------------------------------
ProbeRAM:
        MOVEQ     #-1,D3                        ; all ones, for the data bus
        ; Make the first pattern: the same byte 4 times.
        MOVEQ     #0,D2
        MOVE.B    D0,D2
        LSL.L     #8,D2
        MOVE.B    D0,D2
        LSL.L     #8,D2
        MOVE.B    D0,D2
        LSL.L     #8,D2
        MOVE.B    D0,D2
        ; Make the address.
        LSL.L     #8,D0
        LSL.L     #8,D0
        MOVEA.L   D0,A1
        MOVEQ     #7,D0                         ; 8 patterns
        CLR.L     (A4)                          ; the image address starts at zero
ProbeRAM.nextPattern:
        MOVE.L    D2,(A1)                       ; write the pattern
        TST.L     (A4)                          ; does it show at the lower address too?
        BNE.S     ProbeRAM.done                 ; yes: only an image, no RAM
        ; Write ones to a different address. If there is no RAM, the lines of the data bus can keep
        ; the last value for a short time. The source of 1994 writes ones for the same cause
        ; (SizeMem.a:216-218, 1063). Here the TST also reads zeros after the pattern.
        MOVE.L    D3,$0004
        MOVE.L    D3,$0004
        MOVE.L    (A1),D1                       ; read the pattern back
        ; Compare the 4 bytes, one at a time. D2 has 4 equal bytes, thus its rotations have no
        ; effect.
        CMP.B     D1,D2
        BEQ.S     ProbeRAM.good
        ROR.L     #8,D1
        ROR.L     #8,D2
        CMP.B     D1,D2
        BEQ.S     ProbeRAM.good
        ROR.L     #8,D1
        ROR.L     #8,D2
        CMP.B     D1,D2
        BEQ.S     ProbeRAM.good
        ROR.L     #8,D1
        ROR.L     #8,D2
        CMP.B     D1,D2
        BNE.S     ProbeRAM.done                 ; all 4 bytes are bad: no RAM
ProbeRAM.good:
        ROL.L     #1,D2                         ; the next pattern: each bit moves one position
        DBF       D0,ProbeRAM.nextPattern
        MOVE.L    A1,D6                         ; 8 good patterns: there is RAM
ProbeRAM.done:
        JMP       (A5)
SizeMemSizes:
        DC.B      $08                           ; 512 KB
        DC.B      $10                           ; 1 MB
        DC.B      $20                           ; 2 MB
        DC.B      $28                           ; 2.5 MB
        DC.B      $40                           ; 4 MB
        DC.B      $FF                           ; end of the table
SizeMemImages:
        DC.L      $00000000                     ; 512 KB
        DC.L      $00000000                     ; 1 MB
        DC.L      $00000000                     ; 2 MB
        DC.L      $00200000                     ; 2.5 MB: a bank of 512 KB at 2 MB shows there again
        DC.L      $00000000                     ; 4 MB, not used

;---------------------------------------------------------------------------------------------------
; DataBusTest                                                                               $002694
;
; Tests the lines of the data bus. The routine writes a long with one 1 bit at address 0 and a long
; with one 0 bit at address 4. Then it reads them. The 2 bits move through all 32 positions, 8
; times. The start-up test calls it before all other RAM tests.
;
; In:    D6.L  bad bits from before, usually 0
;        A6    the return address. The code uses no stack
; Out:   D6.L  a bit mask of the bad data lines, 0 to 15. Zero if all are good
; Uses:  D0-D2, D6, A0
; Name:  Apple, STCritTests.a:131
; Apple: OS/StartMgr/STCritTests.a:131-160
;---------------------------------------------------------------------------------------------------
DataBusTest:
        MOVEQ     #1,D0                         ; one 1 bit
        MOVE.L    D0,D1
        NEG.L     D1
        SUBQ.L    #1,D1                         ; $FFFFFFFE: one 0 bit
        SUBA.L    A0,A0                         ; test at address 0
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
; StartUpROMTest                                                                            $0026C8
;
; Tests the ROM at start-up. It adds all words of the ROM after the first long. The sum must be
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
        LEA       MYFIRSTPROC.L,A0
        MOVE.L    (A0)+,D4                      ; the correct sum
        MOVE.L    #$1FFFE,D3                    ; 131070 words: 256 KB less the first long
StartUpROMTest.nextWord:
        MOVE.W    (A0)+,D0
        ADD.L     D0,D1
        SUBQ.L    #1,D3
        BNE.S     StartUpROMTest.nextWord
        ; Apple's source keeps these 2 NOPs for use with an emulator.
        NOP
        NOP
        EOR.L     D4,D1                         ; is the sum good?
        BEQ.S     StartUpROMTest.done
        MOVE.W    #-1,D6
StartUpROMTest.done:
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; Mod3Test                                                                                  $0026F0
;
; Tests all RAM between 2 addresses fast. Each long of the RAM goes through 3 patterns, and each bit
; is 1 in 2 of them and 0 in one. The routine does not look at each long. It makes each long from
; the long before it, thus an error moves to the end. Then it looks only at the last 3 longs.
;
; In:    A0    the start
;        A1    the end plus 1. The minimum length is 3 longs
;        D6.L  bad bits from before, usually 0
;        A6    the return address. The code uses no stack
; Out:   D6.L  a bit mask of the bad data lines, 0 to 15. Zero if the RAM is good
;        A0, A1  do not change
; Uses:  D0-D6, A2, A4
; Name:  Apple, STCritTests.a:268. The source there has faster loops
; Apple: OS/StartMgr/STCritTests.a:202-421
;---------------------------------------------------------------------------------------------------
Mod3Test:
        ; Step 1. Calculate the number of 12-byte blocks. The quotient can be more than 16 bits, the
        ; limit of DIVU. Thus the routine divides 2 times: first the high word, then its remainder
        ; together with the low word.
        MOVEA.L   A0,A2
        MOVE.L    A1,D3
        SUB.L     A0,D3
        MOVE.W    D3,D5                         ; D5.W = the low word of the length
        CLR.W     D3
        SWAP      D3                            ; D3.L = the high word
        DIVU.W    #$C,D3                        ; D3.W = the high word of the quotient
        SWAP      D3                            ; its remainder
        SWAP      D5
        MOVE.W    D3,D5                         ; goes above the low word
        SWAP      D5
        SWAP      D3                            ; D3.W = the high word of the quotient again
        DIVU.W    #$C,D5                        ; D5.W = the low word of the quotient
        ; One DBF loop in a second one counts to 32 bits. A low word of 0 borrows from the high
        ; word.
        BNE.S     Mod3Test.count
        SUBQ.W    #1,D3
Mod3Test.count:
        SUBQ.W    #1,D5
        MOVEQ     #$C,D4                        ; bytes in a block
        ; Step 2. Fill the RAM. Call the 3 patterns P0, P1 and P2. The exclusive OR of 2 of them is
        ; always the third.
        MOVEM.L   Mod3Test.patterns(PC),D0-D2
Mod3Test.fill:
        MOVEM.L   D0-D2,(A2)
        ADDA.L    D4,A2
        DBF       D5,Mod3Test.fill
        DBF       D3,Mod3Test.fill
        ; Fill the last 0, 1 or 2 longs. D4 becomes the position in the table of the 3 longs that
        ; must be at the end after step 4.
        MOVEQ     #4,D4                         ; no long stays: the end is P1, P2, P0
        CMPA.L    A2,A1
        BEQ.S     Mod3Test.filled
        MOVE.L    D0,(A2)+                      ; the first long
        MOVEQ     #8,D4                         ; one long: the end is P2, P0, P1
        CMPA.L    A2,A1
        BEQ.S     Mod3Test.filled
        MOVE.L    D1,(A2)+                      ; the second long
        MOVEQ     #0,D4                         ; 2 longs: the end is P0, P1, P2
        ; Step 3. Change each long to the next pattern. P0, P1, P2 becomes P2, P0, P1. Each long
        ; gets the exclusive OR with the new value of the long below it. A bad bit thus goes into
        ; all longs above it.
Mod3Test.filled:
        MOVEA.L   A0,A2
        MOVE.L    A1,D3
        SUB.L     A0,D3
        SUBQ.L    #4,D3
        LSR.L     #2,D3
        MOVE.L    D3,D5                         ; the number of longs less 1, also for step 4
        EOR.L     D1,(A2)                       ; the first long has no long below it: P0 becomes P2
        ; The result in D2 has no use, because the next instruction loads D2. Its operand puts ones
        ; on the data bus. Apple's source says that it helps floating bits to go up.
        ADDI.L    #-1,D2
Mod3Test.shift1:
        MOVE.L    (A2)+,D2
        EOR.L     D2,(A2)
        SUBQ.L    #1,D3
        BNE.S     Mod3Test.shift1
        ; Step 4. The same again. P2, P0, P1 becomes P1, P2, P0.
        MOVEA.L   A0,A2
        EOR.L     D0,(A2)                       ; P2 becomes P1
        ADDI.L    #-1,D2
Mod3Test.shift2:
        MOVE.L    (A2)+,D2
        EOR.L     D2,(A2)
        SUBQ.L    #1,D5
        BNE.S     Mod3Test.shift2
        ; Step 5. Compare the last 3 longs. An error from step 3 shows only in each second long
        ; after step 4. Thus one long is not sufficient.
        MOVEM.L   -$C(A1),D0-D2                 ; the last 3 longs
        LEA       Mod3Test.patterns(PC),A4
        MOVEM.L   0(A4,D4.W),D3-D5              ; the correct values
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
Mod3Test.patterns:
        DC.L      $6DB6DB6D,$B6DB6DB6,$DB6DB6DB ; P0, P1, P2: the bits 011 again and again
        DC.L      $6DB6DB6D                     ; P0 again, because the 3 longs can start at P1 or P2
        DC.L      $B6DB6DB6                     ; P1 again

;---------------------------------------------------------------------------------------------------
; RevMod3Test                                                                               $0027A6
;
; The same test as Mod3Test, but from the top down. An error moves to the start of the RAM, and the
; routine looks at the first 3 longs. This is test 5 of the Test Manager. The start-up code does not
; use it.
;
; In:    A0    the start
;        A1    the end plus 1. The minimum length is 3 longs
;        D6.L  bad bits from before, usually 0
;        A6    the return address. The code uses no stack
; Out:   D6.L  a bit mask of the bad data lines, 0 to 15. Zero if the RAM is good
;        A0, A1  do not change
; Uses:  D0-D6, A3, A4
; Name:  Apple, STCritTests.a:497
; Apple: OS/StartMgr/STCritTests.a:423-642
;---------------------------------------------------------------------------------------------------
RevMod3Test:
        ; Step 1. Calculate the number of 12-byte blocks with 2 divisions, as in Mod3Test.
        MOVEA.L   A1,A3
        MOVE.L    A1,D3
        SUB.L     A0,D3
        MOVE.W    D3,D5                         ; D5.W = the low word of the length
        CLR.W     D3
        SWAP      D3                            ; D3.L = the high word
        DIVU.W    #$C,D3
        SWAP      D3                            ; its remainder
        SWAP      D5
        MOVE.W    D3,D5                         ; goes above the low word
        SWAP      D5
        SWAP      D3                            ; D3.W = the high word of the quotient
        DIVU.W    #$C,D5                        ; D5.W = the low word of the quotient
        BNE.S     RevMod3Test.count             ; 0: borrow from the high word
        SUBQ.W    #1,D3
RevMod3Test.count:
        SUBQ.W    #1,D5
        MOVEQ     #$C,D4                        ; no use here: -(A3) does the step
        ; Step 2. Fill the RAM from the top down with the 3 patterns P0, P1 and P2.
        MOVEM.L   RevMod3Test.patterns(PC),D0-D2
RevMod3Test.fill:
        MOVEM.L   D0-D2,-(A3)
        DBF       D5,RevMod3Test.fill
        DBF       D3,RevMod3Test.fill
        ; Fill the first 0, 1 or 2 longs. D4 becomes the position in the table of the 3 longs that
        ; must be at the start after step 4.
        MOVEQ     #8,D4                         ; no long stays: the start is P2, P0, P1
        CMPA.L    A3,A0
        BEQ.S     RevMod3Test.filled
        MOVE.L    D2,-(A3)
        MOVEQ     #4,D4                         ; one long: the start is P1, P2, P0
        CMPA.L    A3,A0
        BEQ.S     RevMod3Test.filled
        MOVE.L    D1,-(A3)
        MOVEQ     #0,D4                         ; 2 longs: the start is P0, P1, P2
        ; Step 3. Each long gets the exclusive OR with the new value of the long above it. A bad bit
        ; goes into all longs below it.
RevMod3Test.filled:
        MOVEA.L   A1,A3
        SUBQ.L    #4,A3                         ; the last long
        MOVE.L    A3,D3
        SUB.L     A0,D3
        LSR.L     #2,D3
        MOVE.L    D3,D5                         ; the number of longs less 1, also for step 4
        EOR.L     D1,(A3)                       ; P2 becomes P0
        ADDI.L    #-1,D0                        ; D0 has no use here: the operand puts ones on the data bus
RevMod3Test.shift1:
        MOVE.L    (A3),D0
        EOR.L     D0,-(A3)
        SUBQ.L    #1,D3
        BNE.S     RevMod3Test.shift1
        ; Step 4. The same again.
        MOVEA.L   A1,A3
        SUBQ.L    #4,A3
        EOR.L     D2,(A3)                       ; P0 becomes P1
        ADDI.L    #-1,D0
RevMod3Test.shift2:
        MOVE.L    (A3),D0
        EOR.L     D0,-(A3)
        SUBQ.L    #1,D5
        BNE.S     RevMod3Test.shift2
        ; Step 5. Compare the first 3 longs.
        MOVEM.L   (A0),D0-D2
        LEA       RevMod3Test.patterns(PC),A4
        MOVEM.L   0(A4,D4.W),D3-D5              ; the correct values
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
RevMod3Test.patterns:
        DC.L      $6DB6DB6D,$B6DB6DB6,$DB6DB6DB ; P0, P1, P2
        DC.L      $6DB6DB6D                     ; P0 again
        DC.L      $B6DB6DB6                     ; P1 again

;---------------------------------------------------------------------------------------------------
; RomTest                                                                                   $00285A
;
; Tests each ROM chip separately. The SE has 2 ROM chips: one holds the bytes at even addresses, and
; the other the bytes at odd addresses. The ROM has a sum for each chip at $000030, with space for 4
; chips. This is test 4 of the Test Manager. The start-up code does not use it.
;
; In:    D6.L  0 from the caller
;        A6    the return address. The code uses no stack
; Out:   D6.L  bit 0 = the chip with the even bytes is bad, bit 1 = the chip with the odd bytes is
;        bad. Bits 2 and 3 are for chips that the SE does not have
; Uses:  D0-D6, A0-A2
; Name:  Apple, STCritTests.a:663
; Apple: OS/StartMgr/STCritTests.a:663-767
;---------------------------------------------------------------------------------------------------
RomTest:
        LEA       ROMByteSums.L,A1              ; the 4 sums
        LEA       MYFIRSTPROC.L,A0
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
        LEA       $440000,A1                    ; the end of the ROM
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
        MOVE.L    (A2)+,D4                      ; must be 0 in the SE
        EOR.L     D4,D2
        BEQ.S     RomTest.fourth
        BSET      #2,D6
RomTest.fourth:
        MOVE.L    (A2)+,D4                      ; must be 0 in the SE
        EOR.L     D4,D3
        BEQ.S     RomTest.done
        BSET      #3,D6
RomTest.done:
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; ExtRAMTest                                                                                $0028CA
;
; Tests RAM between 2 addresses fully. It looks at each long before each change, first from the
; bottom up and then from the top down. If the change of one long also changes a different long, the
; next look finds that. This is test 6 of the Test Manager. The start-up code does not use it.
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
; AddrLineTest                                                                              $002928
;
; Tests the address lines. It writes each power of 2 as a long at the address with the same number:
; 4 at $4, 8 at $8, 16 at $10, and so on. If a line is bad, 2 of these addresses are the same
; position in RAM, and one long has an incorrect number. The test does not put the old contents of
; the low memory back.
;
; In:    SP    near the top of the RAM. The start-up test puts the size of the RAM there
;        A6    the return address. The code uses no stack
; Out:   D6.L  0 if all lines are good. If not, the bits that are different
; Uses:  D0, D5, D6, A0, A2
; Name:  Apple, STCritTests.a:911
; Apple: OS/StartMgr/STCritTests.a:894-1025. The source there gets the RAM size in another way
;---------------------------------------------------------------------------------------------------
AddrLineTest:
        ; Step 1. Find the highest address to test. This is the size of the first bank, 2 MB with
        ; large RAM chips or 512 KB with small ones. If there is no RAM at that address, use half of
        ; it.
        MOVE.L    SP,D0
        LEA       $80000,A2                     ; 512 KB
        CMPI.L    #$100000,D0                   ; more than 1 MB of RAM?
        BLE.S     AddrLineTest.top
        LEA       $200000,A2                    ; 2 MB
AddrLineTest.top:
        CMPA.L    A2,SP
        BGT.S     AddrLineTest.start            ; there is RAM at A2
        MOVE.L    A2,D0
        LSR.L     #1,D0
        MOVEA.L   D0,A2
        ; Step 2. Write from the bottom up.
AddrLineTest.start:
        CLR.L     $0000
        MOVEQ     #4,D5                         ; the first address after 0
AddrLineTest.writeUp:
        MOVEA.L   D5,A0
        MOVE.L    D5,(A0)
        LSL.L     #1,D5                         ; the next address line
        CMP.L     A2,D5
        BLE.S     AddrLineTest.writeUp
        ; Step 3. Read all longs back.
        SUBA.L    A0,A0
        MOVE.L    (A0),D0
        BNE.S     AddrLineTest.done             ; address 0 is not 0: error
        MOVEQ     #4,D5
AddrLineTest.read1:
        MOVEA.L   D5,A0
        MOVE.L    (A0),D0
        EOR.L     D5,D0
        BNE.S     AddrLineTest.done
        LSL.L     #1,D5
        CMP.L     A2,D5
        BLE.S     AddrLineTest.read1
        ; Step 4. Write the same longs again, from the top down.
        MOVE.L    A2,D5
        LSL.L     #1,D5                         ; the loop divides first
AddrLineTest.writeDown:
        LSR.L     #1,D5
        CMPI.L    #4,D5
        BLT.S     AddrLineTest.check2
        MOVEA.L   D5,A0
        MOVE.L    D5,(A0)
        BRA.S     AddrLineTest.writeDown
        ; Step 5. Read all longs back again.
AddrLineTest.check2:
        SUBA.L    A0,A0
        MOVE.L    (A0),D0
        BNE.S     AddrLineTest.done
        MOVEQ     #4,D5
AddrLineTest.read2:
        MOVEA.L   D5,A0
        MOVE.L    (A0),D0
        EOR.L     D5,D0
        BNE.S     AddrLineTest.done
        LSL.L     #1,D5
        CMP.L     A2,D5
        BLE.S     AddrLineTest.read2
        MOVEQ     #0,D0                         ; no error
AddrLineTest.done:
        MOVE.L    D0,D6
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; NoTest                                                                                    $00299E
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
NumCritTests:
        DC.W      8                             ; the number of tests in TJump
TJump:
        DC.W      SizeMem-TJump                 ; test 0: the size of the RAM
        DC.W      DataBusTest-TJump             ; test 1: data lines
        DC.W      Mod3Test-TJump                ; test 2: fast RAM test, from the bottom up
        DC.W      AddrLineTest-TJump            ; test 3: address lines
        DC.W      RomTest-TJump                 ; test 4: each ROM chip
        DC.W      RevMod3Test-TJump             ; test 5: fast RAM test, from the top down
        DC.W      ExtRAMTest-TJump              ; test 6: full RAM test
        DC.W      NoTest-TJump                  ; test 7: no test

;---------------------------------------------------------------------------------------------------
; SystemBeep                                                                                $0029B4
;
; The trap _SysBeep: gets the attention of the user. If the Sound Driver plays a sound or the volume
; is 0, the menu bar flashes. If not, the speaker beeps.
;
; In:    4(SP).W  the length of the beep, in ticks. BootBeep plays 2 ticks more
; Out:   none. The routine removes its argument from the stack
; Uses:  A0
; Name:  Apple, map. VectorTable.a:251 has SYSBEEP, the name of the trap
; Apple: Patches/SysBeepPatch.a:81-108 is a later form of the same routine
;---------------------------------------------------------------------------------------------------
SystemBeep:
        MOVEM.L   D0-D7/A1-A6,-(SP)
        TST.B     SoundActive                   ; does the Sound Driver play a sound?
        BNE.S     SystemBeep.flash              ; yes: no beep
        TST.B     SdVolume
        BNE.S     SystemBeep.beep               ; volume above 0: beep
SystemBeep.flash:
        TST.B     WWExist                       ; 0 = the Window Manager is ready
        BNE.S     SystemBeep.done               ; not ready, thus no menu bar: do nothing
        CLR.L     -(SP)                         ; 2 arguments, one for each _FlashMenuBar: 0 = all of the menu bar
        _FlashMenuBar
        SUBA.L    A0,A0                         ; a wait of 8 ticks
        ADDQ.W    #8,A0
        ; A side effect: _Delay sets the interrupt mask to 0. After this path interrupts are on, also
        ; if the caller had them off. The path with the beep keeps the mask.
        _Delay
        _FlashMenuBar                           ; back to normal, with the second 0
        BRA.S     SystemBeep.done
SystemBeep.beep:
        MOVE.W    14*4+4(SP),D0                 ; the length, above 14 registers and the return address
        BSR.W     BootBeep
SystemBeep.done:
        MOVEM.L   (SP)+,D0-D7/A1-A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #2,SP                         ; remove the argument
        JMP       (A0)
