; TMPROC.s
; The Test Manager (OS/StartMgr/USTTestMgr.a)
; $000FB0-$001CD6
;
; The start of STARTTEST.s also tells about this file.
;
; FAULTS. TestManager, TMStoreBlocks and TMRestart have faults.

;---------------------------------------------------------------------------------------------------
; TestManager                                                                               $000FB0
;
; The trap _TestManager ($A06B). Does the tests of the ROM for a program. The request is a record: a
; word of flags, a byte with the test number, a byte with the number of cycles (0 = 256), and 2 RAM
; addresses, start and end.
;
;  D0.W  what it does
;  0  do the request, with a test of the table TJump
;  1  no function
;  2  set the interrupts off
;  3  start the serial Test Manager, TMRestart
;  4  as 0, but the values are in registers
;  5  as 0, but the test number is a mask of the tests 0 to 7
;  6  as 4, but the test number is a mask of the tests 0 to 7
;  7  tests 2, 5 and 6, from a mask, in blocks of 64 KB from address 0. Then a new start
;  8  as 0, with a test of the table NJUMP. The number is $80 or more
;
; The flags of the request are tmStop, tmLoop, tmPram and tmBoot. A minor code that is not 0 is an
; error. Test 0 gives the size of the RAM as the minor code, thus the routine always sees an error
; there. The flag tmPram has an effect only for command 7: for the others, StoreResults does
; nothing in this ROM. The commands 7 and 8 do not examine tmBoot.
;
; Map:   TESTMANAGER and TMPROC
; In:    D0.W  command
;        A0    the request, for commands 0, 5, 7 and 8
;        D7, A0, A1, D6 = 0  the values, for commands 4 and 6
; Out:   D6.L  minor code of the last test, for commands 0, 4, 5, 6 and 8
;        D7.L  the flags and the test number. The count of cycles is 0 if all cycles are done
; Uses:  D6, D7. Command 2: SR, no interrupts of levels 1 to 3
; Apple: OS/StartMgr/USTTestMgr.a:329-647
;---------------------------------------------------------------------------------------------------
TestManager:
TMPROC:
        MOVEM.L   D0-D5/A0-A6,-(SP)
        MOVE.W    SR,-(SP)
        ORI.W     #$300,SR                      ; no interrupts of levels 1 to 3
        TST.W     D0
        BEQ.S     TestManager.cmd0              ; 0: do a request
        SUBQ.W    #1,D0
        BEQ.W     TestMgrExit                   ; 1: no function
        SUBQ.W    #1,D0
        BEQ.W     TestManager.cmd2              ; 2: interrupts off
        SUBQ.W    #1,D0
        BEQ.W     TMRestart                     ; 3: serial Test Manager
        SUBQ.W    #1,D0
        BEQ.S     TestManager.cmd4              ; 4: values in registers
        SUBQ.W    #1,D0
        BEQ.S     TestManager.cmd5              ; 5: mask of tests
        SUBQ.W    #1,D0
        BEQ.W     TMMaskCycle                   ; 6: mask, values in registers
        SUBQ.W    #1,D0
        BEQ.W     TestManager.blocks            ; 7: RAM in blocks
        SUBQ.W    #1,D0
        BEQ.W     cmd8                          ; 8: tests that are not critical
        BRA.W     TestMgrExit
TestManager.cmd0:
        MOVEQ     #0,D6                         ; no error
        MOVE.L    (A0),D7                       ; flags, test number, cycles
        MOVEA.L   tmReqHigh(A0),A1
        MOVEA.L   tmReqLow(A0),A0
TestManager.cmd4:
        MOVE.W    D7,D1
        LSR.W     #8,D1                         ; test number
        CMP.W     MAXTEST(PC),D1
        BGE.W     TestMgrExit                   ; no such test
        ASL.W     #1,D1
        LEA       TJump(PC),A5
        MOVE.W    0(A5,D1.W),D1
        LEA       0(A5,D1.W),A5                 ; A5 = the test
        ; Do the test until all cycles are complete. The low byte of D7 is the counter: 0 means 256
        ; cycles.
TestManager.loop:
        LEA       TestManager.testDone(PC),A6   ; each cycle of the test
TMCallTest:
        JMP       (A5)
TestManager.testDone:
        TST.L     D6
        BEQ.S     TestManager.noErr
        BTST      #tmLoop,D7
        BEQ.S     TestManager.stp
TestManager.TestLoop:
        LEA       TestManager.TestLoop(PC),A6   ; do the defective test again and again
        JMP       (A5)
TestManager.stp:
        BTST      #tmStop,D7
        BNE.S     StopTest
TestManager.noErr:
        SUBQ.B    #1,D7                         ; the next cycle
        BNE.S     TestManager.loop
StopTest:
        BTST      #tmPram,D7
        BEQ.S     TestManager.noStore
        LEA       TestManager.noStore(PC),A6
        JMP       StoreResults(PC)              ; no effect: StoreResults only returns
TestManager.noStore:
        BTST      #tmBoot,D7
        BEQ.W     TestMgrExit
        LEA       StBoot(PC),A0
        JMP       (A0)
TestManager.cmd5:
        MOVEQ     #0,D6
        MOVE.L    (A0),D7
        MOVEA.L   tmReqHigh(A0),A1
        MOVEA.L   tmReqLow(A0),A0
TMMaskCycle:
        ; In Apple's source this is cmd6 (USTTestMgr.a:571).
        ; Commands 5 and 6: bits 8-15 of D7 are the tests 0-7. Do each test that has its bit, in
        ; this order.
        BTST      #8,D7                         ; D7 = the mask, the flags and the number of cycles
        BEQ.S     TestManager.test1
        MOVEQ     #0,D1
        LEA       TestManager.done0(PC),A6
        BRA.W     TMMaskTest
TestManager.done0:
        TST.L     D6
        BNE.W     TMMaskError                   ; error
TestManager.test1:
        BTST      #9,D7
        BEQ.S     TestManager.test2
        MOVEQ     #1,D1
        LEA       TestManager.done1(PC),A6
        BRA.S     TMMaskTest
TestManager.done1:
        TST.L     D6
        BNE.W     TMMaskError
TestManager.test2:
        BTST      #$A,D7
        BEQ.S     TestManager.test3
        MOVEQ     #2,D1
        LEA       TestManager.done2(PC),A6
        BRA.S     TMMaskTest
TestManager.done2:
        TST.L     D6
        BNE.S     TMMaskError
TestManager.test3:
        BTST      #$B,D7
        BEQ.S     TestManager.test4
        MOVEQ     #3,D1
        LEA       TestManager.done3(PC),A6
        BRA.S     TMMaskTest
TestManager.done3:
        TST.L     D6
        BNE.S     TMMaskError
TestManager.test4:
        BTST      #$C,D7
        BEQ.S     TestManager.test5
        MOVEQ     #4,D1
        LEA       TestManager.done4(PC),A6
        BRA.S     TMMaskTest
TestManager.done4:
        TST.L     D6
        BNE.S     TMMaskError
TestManager.test5:
        BTST      #$D,D7
        BEQ.S     TestManager.test6
        MOVEQ     #5,D1
        LEA       TestManager.done5(PC),A6
        BRA.S     TMMaskTest
TestManager.done5:
        TST.L     D6
        BNE.S     TMMaskError
TestManager.test6:
        BTST      #$E,D7
        BEQ.S     TestManager.test7
        MOVEQ     #6,D1
        LEA       TestManager.done6(PC),A6
        BRA.S     TMMaskTest
TestManager.done6:
        TST.L     D6
        BNE.S     TMMaskError
TestManager.test7:
        BTST      #$F,D7
        BEQ.S     cntPass_TestManager
        MOVEQ     #7,D1
        LEA       TestManager.done7(PC),A6
        BRA.S     TMMaskTest
TestManager.done7:
        TST.L     D6
        BNE.S     TMMaskError
        BRA.S     cntPass_TestManager
TMMaskTest:
        ASL.W     #1,D1                         ; TJump has 2 bytes for each test
        LEA       TJump(PC),A5
        MOVE.W    0(A5,D1.W),D1
        LEA       0(A5,D1.W),A5                 ; A5 = the test
        JMP       (A5)
TMMaskError:
        BTST      #tmLoop,D7
        BEQ.S     TestManager.26
TestManager.25:
        LEA       TestManager.25(PC),A6         ; do the defective test again and again
        JMP       (A5)
TestManager.26:
        BTST      #tmStop,D7
        BNE.W     StopTest
cntPass_TestManager:
        ; After an error without tmStop and tmLoop, the next cycle starts, and D6 keeps the bad
        ; bits. Tests 1, 2, 4, 5 and 6 only set bits in D6. If one of them is the first test of the
        ; mask, it thus gives an error again, also if its result is good. The tests after it do not
        ; start. An exception: tests 2 and 5 clear the high word of D6. Test 3 can have its bad bits
        ; only there.
        SUBQ.B    #1,D7
        ; Bit 15 is also the bit of test 7. With it the mask of tests gets 256 more cycles, because
        ; the count in D7.B is 0 at this place. Apple's comment says that it doubles the count
        ; (USTTestMgr.a:644).
        BNE.W     TMMaskCycle
        BCLR      #15,D7
        BNE.W     TMMaskCycle
        BRA.W     StopTest
TestMgrExit:
        MOVE.W    (SP)+,SR
TestManager.restore:
        MOVEM.L   (SP)+,D0-D5/A0-A6
        RTS
TestManager.cmd2:
        MOVE.W    (SP)+,D0                      ; command 2: the mask of the interrupts stays at 3
        BRA.S     TestManager.restore
        ; Command 7. The program is lost, because the tests change all the RAM. Thus the stack is at
        ; the end of the screen memory.
TestManager.blocks:
        LEA       HcVideoEnd,SP
        LINK.W    A4,#-tmcFrame
        LEA       -tmcFrame(A4),A1
        LEA       HcVideoEnd,A2
        ; Clear the frame.
        MOVEQ     #0,D1
TestManager.clear:
        MOVE.B    D1,(A1)+
        CMPA.L    A1,A2
        BHI.S     TestManager.clear
        ; Copy the request into the frame.
        LEA       tmcRequest(A4),A1
        MOVEQ     #$11,D1                       ; 18 bytes: 6 more than the usual request
TestManager.copy:
        MOVE.B    (A0)+,(A1)+
        DBF       D1,TestManager.copy
        MOVEQ     #0,D6                         ; no error
        MOVE.L    tmcRequest(A4),D7             ; the flags, the mask of the tests and the number of cycles
TestManager.blockCycle:
        BTST      #$A,D7                        ; the bit of test 2: Mod3Test
        BEQ.S     TestManager.try5
        MOVE.W    #2,tmcTest(A4)
        BSR.S     TMTestBlocks
        BNE.S     TestManager.blockError        ; there are errors
TestManager.try5:
        BTST      #$D,D7                        ; the bit of test 5: RevMod3Test
        BEQ.S     TestManager.try6
        MOVE.W    #5,tmcTest(A4)
        BSR.S     TMTestBlocks
        BNE.S     TestManager.blockError
TestManager.try6:
        BTST      #$E,D7                        ; the bit of test 6: ExtRAMTest
        BEQ.S     TestManager.blocksGood
        MOVE.W    #6,tmcTest(A4)
        BSR.S     TMTestBlocks
        BNE.S     TestManager.blockError
TestManager.blocksGood:
        BRA.S     TMBlockNext
TestManager.blockError:
        BTST      #tmLoop,D7
        BEQ.S     TestManager.noLoop
TestManager.repeat:
        BSR.S     TMTestBlocks                  ; the same test forever
        BRA.S     TestManager.repeat
TestManager.noLoop:
        BTST      #tmStop,D7
        BNE.S     TestManager.blockEnd
TMBlockNext:
        SUBQ.B    #1,D7                         ; the next cycle
        BNE.S     TestManager.blockCycle
        BCLR      #15,D7                        ; bit 15 of the mask = 256 more cycles
        BNE.S     TestManager.blockCycle
TestManager.blockEnd:
        BTST      #tmPram,D7
        BEQ.S     TestManager.newStart
        BSR.W     TMStoreBlocks                 ; the errors go to the parameter RAM
TestManager.newStart:
        LEA       StBoot(PC),A0                 ; the RAM has no program and no system now
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; TMTestBlocks                                                                              $0011C0
;
; Does one test of the table TJump for the RAM, in blocks of 64 KB from address 0 to the end address
; of the request. The first block always gets the test. A part of less than 64 KB at the end gets
; no test. It counts the blocks with an error, and keeps the first 4 errors. Command 7 of
; _TestManager uses it.
;
; In:    A4    the frame of TestManager: tmcTest, tmcRequest
; Out:   D6.W  the number of errors since the start of the command. The condition codes are set from
;              it
;        tmcErrors, tmcLog, tmcLogPos, tmcBlock
; Uses:  D0-D6, A0-A2, A5, A6
; Name:  ours
;---------------------------------------------------------------------------------------------------
TMTestBlocks:
        MOVEQ     #0,D6
        CLR.B     tmcBlock(A4)
        MOVE.W    tmcTest(A4),D1
        SUBA.L    A0,A0                         ; the first block
        MOVEA.L   #$10000,A1
        ASL.W     #1,D1                         ; TJump has 2 bytes for each test
        LEA       TJump(PC),A5
        MOVE.W    0(A5,D1.W),D1
        LEA       0(A5,D1.W),A5                 ; A5 = the test
        LEA       TMTestBlocks.done(PC),A6
TMTestBlocks.block:
        JMP       (A5)                          ; the tests keep A0, A1, A5 and A6
TMTestBlocks.done:
        ADDA.L    #$10000,A0                    ; the next block
        ADDA.L    #$10000,A1
        ADDQ.B    #1,tmcBlock(A4)
        TST.L     D6                            ; D6 = a bit mask of the bad data lines
        BNE.S     TMTestBlocks.error
TMTestBlocks.next:
        CMPA.L    tmcRequest+tmReqHigh(A4),A1   ; the end address of the request
        BLE.S     TMTestBlocks.block            ; the block is in the area
        BRA.S     TMTestBlocks.end
TMTestBlocks.error:
        MOVE.L    D6,D2                         ; keep the error
        MOVEQ     #0,D6
        ADDQ.W    #1,tmcErrors(A4)
        MOVE.B    tmcBlock(A4),D0
        SUBQ.B    #1,D0                         ; the count is already one higher
        MOVE.W    tmcLogPos(A4),D1
        CMPI.W    #9,D1                         ; 12 bytes: the log is full
        BHI.S     TMTestBlocks.full
        LEA       tmcLog(A4),A2
        MOVE.B    D0,0(A2,D1.W)                 ; the number of the block
        ADDQ.W    #1,D1
        ROR.W     #8,D2                         ; the high byte of the bit mask
        MOVE.B    D2,0(A2,D1.W)
        ADDQ.W    #1,D1
        ROR.W     #8,D2                         ; the low byte
        MOVE.B    D2,0(A2,D1.W)
        ADDQ.W    #1,D1
        MOVE.W    D1,tmcLogPos(A4)
TMTestBlocks.full:
        BRA.S     TMTestBlocks.next
TMTestBlocks.end:
        MOVE.W    tmcErrors(A4),D6
        RTS

;---------------------------------------------------------------------------------------------------
; TMStoreBlocks                                                                             $001240
;
; Writes the errors of command 7 into the parameter RAM: the byte $64, the number of errors (2
; bytes) and the 4 errors of tmcLog. The entry cmd8 is command 8 of _TestManager. It does the
; tests of the table NJUMP.
;
; In:    A4    the frame of TestManager
; Out:   none
; Uses:  D0-D3, D5, A0, A1, A3, A5, A6
; Name:  ours
; Apple: OS/StartMgr/USTTestMgr.a:656-710 (only for cmd8)
;---------------------------------------------------------------------------------------------------
TMStoreBlocks:
        MOVEQ     #$64,D2                       ; the mark of these data
        MOVEQ     #$70,D1                       ; the address in the power chip. For _ReadXPRam it is $F0
        MOVE.L    A4,-(SP)
        LEA       TMStoreBlocks.marked(PC),A6
        JMP       WrXByte(PC)
TMStoreBlocks.marked:
        MOVEA.L   (SP)+,A4
        LEA       tmcErrors(A4),A0
        LEA       tmcLog+11(A4),A1              ; the last byte of the log
        SUBA.L    A0,A1
        MOVE.L    A1,D0                         ; 13, thus 14 bytes
        MOVEQ     #$71,D1                       ; the bytes $71 to $7E
        LEA       TMStoreBlocks.written(PC),A6
TMStoreBlocks.byte:
        MOVE.B    (A0)+,D2
        MOVEM.L   D0-A6,-(SP)                   ; WrXByte changes many registers
        JMP       WrXByte(PC)
TMStoreBlocks.written:
        MOVEM.L   (SP)+,D0-A6
        ADDQ.B    #1,D1
        DBF       D0,TMStoreBlocks.byte
        RTS
cmd8:
        ; cmd8, command 8. SR and the registers of the program are on the stack, as in
        ; TestManager.
        MOVEQ     #0,D6                         ; no error
        MOVE.L    (A0),D7                       ; flags, test number, cycles
        MOVEA.L   tmReqHigh(A0),A1
        MOVEA.L   tmReqLow(A0),A0
TMStoreBlocks.loop:
        MOVE.L    D7,D1
        ANDI.L    #$FF00,D1
        LSR.W     #8,D1
        ; The first test has the number $80. The code does not look for a number below $80. Such a
        ; number gives an address before the table, and the code jumps to a wrong place.
        SUBI.W    #$80,D1
        CMP.W     MAXNTST(PC),D1
        BGE.S     TMStoreBlocks.exit            ; no such test
        ASL.W     #1,D1
        LEA       NJUMP(PC),A5
        MOVE.W    0(A5,D1.W),D1
        LEA       0(A5,D1.W),A5                 ; A5 = the test
        LEA       TMStoreBlocks.testDone(PC),A6
        JMP       (A5)
TMStoreBlocks.testDone:
        TST.L     D6
        BNE.S     TMStoreBlocks.error
        BRA.S     TMStoreBlocks.cntPass
TMStoreBlocks.error:
        BTST      #tmLoop,D7
        BEQ.S     TMStoreBlocks.stp
TMStoreBlocks.forever:
        LEA       TMStoreBlocks.forever(PC),A6  ; do the defective test again and again
        JMP       (A5)
TMStoreBlocks.stp:
        BTST      #tmStop,D7                    ; stop at an error?
        BNE.S     TMStoreBlocks.exit
TMStoreBlocks.cntPass:
        SUBQ.B    #1,D7                         ; the next cycle
        BNE.S     TMStoreBlocks.loop
TMStoreBlocks.exit:
        MOVE.W    (SP)+,SR
        MOVEM.L   (SP)+,D0-D5/A0-A6
        RTS

;---------------------------------------------------------------------------------------------------
; TMRestart                                                                                 $0012D0
;
; The serial Test Manager. It is the last step after the Sad Mac, and it does not return. It
; gets commands from a test computer at the modem port, with 9600 baud. Each command starts with `*`
; and a letter or digit.
;
;  *S  stops the message
;  *L aaaaaaaa  sets the load address
;  *B nnnn  sets the byte count
;  *D  reads data to the load address
;  *C  sends the sum of the data there
;  *G aaaaaaaa  calls a program
;  *0 aaaaaaaa and *1 aaaaaaaa  set A0 and A1, the limits for a RAM test
;  *4  clears the error codes
;  *5  sends the message each second
;  *7  prevents sleep
;  *A and *H  numbers as hexadecimal digits, or as bytes
;  *R  sends the 2 error codes
;  *M  sends the memory at the load address
;  *E  sends the arguments back, for some commands
;  *I  starts the self-test and the Macintosh again
;  *P ccnn dddd  sends the command c and n bytes to the power chip
;  *T ttttcccc ffff  does test t of TJump c times, with the flags f
;  *N ttttcccc ffff  the same with a test of NJUMP, from $80 on
;  *2, *3, *6, *U, *W and *Q  no function in this ROM
;
; After a command, it sends `*`, the command, CR and LF. It sends back each letter that is not a
; command. The message for "no error" is *APPLE*000000000000*6*: minor code, major code, and 6 for
; the Portable. After the test jumper, the minor code for "no error" is 87654321. If no charger is
; connected, the routine waits for one. If none comes, the machine goes to sleep. *7 and the test
; jumper prevent this.
;
; The code uses no RAM. D7 has the flags and the major code, and D6 the minor code or the sum. A4
; has the load address. D4 has the timer count in the high word and the byte count in the low word.
;
; Map:   TMRESTART and TMENTRY0
; In:    at TMENTRY1: D6.L and D7, the error codes and the flags
; Out:   does not return
; Uses:  all
; Apple: OS/StartMgr/USTTestMgr.a:1083-1935
;---------------------------------------------------------------------------------------------------
TMRestart:
TMENTRY0:
        MOVEQ     #0,D6                         ; no error, no flags
        MOVEQ     #0,D7
TMENTRY1:
        MOVE.W    #powerCntl*256+1,D0
        MOVE.L    #-$9000000,D1                 ; $F7: switch on all but the modem
        LEA       TMRestart.chipsOn(PC),A6
        JMP       QUASIPWRMGR(PC)               ; the power chip
        ; The second command switches the modem off. It uses the lines of a serial port.
TMRestart.chipsOn:
        LEA       TMRestart.modemOff(PC),A6
        MOVE.W    #powerCntl*256+1,D0
        MOVE.L    #$8000000,D1                  ; $08: bit 7 = 0: off, bit 3 = the modem
        JMP       QUASIPWRMGR(PC)
        ; The error codes are in D6 and D7.
TMRestart.modemOff:
        BTST      #tmTest,D7
        BNE.S     TMRestart.SkipSound           ; the jumper is there: no sound
        MOVEA.L   D7,A3                         ; USP keeps D7, because the sound changes it
        MOVE.L    A3,USP
        LEA       SndBase,A3
        LEA       TMRestart.sound4Done(PC),A6
        JMP       ERRORBEEP4(PC)
TMRestart.sound4Done:
        MOVE.L    USP,A3
        MOVE.L    A3,D7
TMRestart.SkipSound:
        ORI.W     #$300,SR                      ; no interrupts of levels 1 to 3
        MOVEQ     #0,D5                         ; no command
        LEA       TMRestart.getCmd(PC),A6
        JMP       InitSCC_MEMTEST(PC)           ; initialize the SCC
        ; The loop of the Test Manager: read a letter, do its command, and send the message if
        ; necessary.
TMRestart.getCmd:
        LEA       TMRestart.input(PC),A6
        JMP       GetChar_MEMTEST(PC)
TMRestart.input:
        TST.W     D5
        BPL.S     TMRestart.gotChar
        ; No input. Without a charger the machine must not use the battery for a long time.
        BTST      #tmNoSleep,D7
        BNE.W     TMRestart.Continue            ; the test jumper or *7: no sleep
        MOVE.W    #batteryRead*256,D0           ; no data
        LEA       TMRestart.haveCharge(PC),A6
        JMP       QUASIPWRMGR(PC)
TMRestart.haveCharge:
        BTST      #24,D1                        ; bit 0 of the first byte of the reply: the charger is connected
        BNE.W     TMRestart.Continue
        ; Wait for 2,049 times 65,536 passes of a short loop. After each of the 2,049 waits, look
        ; for the charger again. The routine reads no input in this time, and the byte count of *B
        ; in D4 is lost.
        MOVE.L    #-$F800,D4                    ; the inner count $FFFF in the high word, and the outer count $0800. A SWAP comes before each use
TMRestart.waitCharge:
        SWAP      D4
TMRestart.inner:
        DBF       D4,TMRestart.inner
        MOVE.W    #batteryRead*256,D0
        LEA       TMRestart.haveCharge2(PC),A6
        JMP       QUASIPWRMGR(PC)
TMRestart.haveCharge2:
        BTST      #24,D1
        BNE.W     TMRestart.Continue            ; the charger is there
        SWAP      D4
        DBF       D4,TMRestart.waitCharge
        ; No charger in all this time, thus sleep. The power chip takes the power away. The next key
        ; starts the machine, because its reset comes to StartBoot.
        MOVE.W    #sleepReq*256+4,D0            ; 4 bytes
        MOVE.L    #sleepSig,D1                  ; 'MATT'
        LEA       TMRestart.Continue(PC),A6
        JMP       QUASIPWRMGR(PC)
TMRestart.gotChar:
        ANDI.B    #$7F,D5                       ; 7 bits
        CMPI.B    #'*',D5
        BNE.S     TMRestart.checkCmd
        BSET      #tmStar,D7                    ; the next letter is a command
        BRA.W     TMRestart.Continue
TMRestart.checkCmd:
        BTST      #tmStar,D7
        BEQ.W     TMRestart.Invalid             ; not a command: send it back
TMRestart.gotStar:
        BCLR      #tmStar,D7
        ; S: stop the message.
        CMPI.B    #'S',D5
        BNE.S     TMRestart.tryL
        BCLR      #tmMsgQ,D7
        BCLR      #tmTimer,D7
        BRA.W     TMRestart.EchoCmd
        ; L: load address. With echo on, the commands L, B, 0, 1, T and N send their arguments back.
TMRestart.tryL:
        CMPI.B    #'L',D5
        BNE.S     TMRestart.tryB
        MOVEQ     #4,D2
        LEA       TMRestart.LoadAddr(PC),A6
        JMP       GetNBytes(PC)
TMRestart.LoadAddr:
        MOVEA.L   D1,A4                         ; A4 = load address
        BTST      #tmEcho,D7
        BEQ.W     TMRestart.EchoCmd
        BCLR      #tmCrLf,D7
        MOVE.L    D1,D0
        MOVEQ     #4,D2
        LEA       TMRestart.EchoCmd(PC),A6
        JMP       PutNBytes(PC)
        ; B: byte count for the next D, C or M, which count it down.
TMRestart.tryB:
        CMPI.B    #'B',D5
        BNE.S     TMRestart.tryD
        MOVEQ     #2,D2
        LEA       TMRestart.ByteCnt(PC),A6
        JMP       GetNBytes(PC)
TMRestart.ByteCnt:
        MOVE.W    D1,D4
        BTST      #tmEcho,D7
        BEQ.W     TMRestart.EchoCmd
        BCLR      #tmCrLf,D7
        MOVE.L    D1,D0
        MOVEQ     #2,D2
        LEA       TMRestart.EchoCmd(PC),A6
        JMP       PutNBytes(PC)
        ; D: read data to the load address. D6 = the sum of the bytes. *R sends it.
TMRestart.tryD:
        CMPI.B    #'D',D5
        BNE.S     TMRestart.tryC
        MOVEQ     #0,D6
        SUBQ.W    #1,D4
        BGE.S     TMRestart.fetch
        CLR.W     D4                            ; a count of 0, or of $8000 and above, reads 1 byte
TMRestart.fetch:
        MOVE.W    #1,D2
        LEA       TMRestart.gotByte(PC),A6
        JMP       GetNBytes(PC)
TMRestart.gotByte:
        MOVE.B    D1,(A4)+
        MOVEQ     #0,D0
        MOVE.B    D1,D0
        ADD.L     D0,D6
        DBF       D4,TMRestart.fetch
        BRA.W     TMRestart.EchoCmd
        ; C: send the sum of the bytes from the load address on, 4 bytes. After *D the load address
        ; is behind the data: set it again before this command.
TMRestart.tryC:
        CMPI.B    #'C',D5
        BNE.S     TMRestart.tryG
        MOVEQ     #0,D6
        SUBQ.W    #1,D4
        BGE.S     TMRestart.sum
        CLR.W     D4                            ; a count of 0, or of $8000 and above, reads 1 byte
TMRestart.sum:
        MOVE.B    (A4)+,D1
        MOVEQ     #0,D0
        MOVE.B    D1,D0
        ADD.L     D0,D6
        DBF       D4,TMRestart.sum
        BCLR      #tmCrLf,D7
        MOVE.L    D6,D0
        MOVEQ     #4,D2
        LEA       TMRestart.EchoCmd(PC),A6
        JMP       PutNBytes(PC)
        ; G: call a program. First send the reply. The program returns through A6, and
        ; the code then sends the reply again.
TMRestart.tryG:
        CMPI.B    #'G',D5
        BNE.S     TMRestart.try0
        MOVEQ     #4,D2                         ; the address of the program
        LEA       TMRestart.gotG(PC),A6
        JMP       GetNBytes(PC)
TMRestart.gotG:
        MOVEA.L   D1,A3                         ; A3 = the program
        MOVE.B    #'*',D0
        LEA       TMRestart.sendG(PC),A6
        JMP       OutChar(PC)
TMRestart.sendG:
        MOVE.B    #'G',D0
        LEA       TMRestart.sendEnd(PC),A6
        JMP       OutChar(PC)
TMRestart.sendEnd:
        BSET      #tmCrLf,D7
        MOVEQ     #0,D2                         ; only CR and LF
        LEA       TMRestart.callIt(PC),A6
        JMP       PutNBytes(PC)
TMRestart.callIt:
        BCLR      #tmCrLf,D7
        LEA       TMRestart.EchoCmd(PC),A6
        JMP       (A3)                          ; D0-D7 and A0-A4 have the values of the Test Manager
        ; 0 and 1: set A0 and A1. If there is no input and tmNoSleep is 0, the loop asks the power
        ; chip for the charger. This changes A0 and A1 again.
TMRestart.try0:
        CMPI.B    #'0',D5
        BNE.S     TMRestart.try1
        MOVEQ     #4,D2
        LEA       TMRestart.LoadA0(PC),A6
        JMP       GetNBytes(PC)
TMRestart.LoadA0:
        MOVEA.L   D1,A0
        BTST      #tmEcho,D7
        BEQ.W     TMRestart.EchoCmd
        BCLR      #tmCrLf,D7
        MOVE.L    D1,D0
        MOVEQ     #4,D2
        LEA       TMRestart.EchoCmd(PC),A6
        JMP       PutNBytes(PC)
TMRestart.try1:
        CMPI.B    #'1',D5
        BNE.S     TMRestart.try2
        MOVEQ     #4,D2
        LEA       TMRestart.LoadA1(PC),A6
        JMP       GetNBytes(PC)
TMRestart.LoadA1:
        MOVEA.L   D1,A1
        BTST      #tmEcho,D7
        BEQ.W     TMRestart.EchoCmd
        BCLR      #tmCrLf,D7
        MOVE.L    D1,D0
        MOVEQ     #4,D2
        LEA       TMRestart.EchoCmd(PC),A6
        JMP       PutNBytes(PC)
        ; 2 and 3 have no function here. In Apple's source of 1994 they are for the cache and the
        ; MMU.
TMRestart.try2:
        CMPI.B    #'2',D5
        BNE.S     TMRestart.try3
        BRA.W     TMRestart.EchoCmd
TMRestart.try3:
        CMPI.B    #'3',D5
        BNE.S     TMRestart.try4
        BRA.W     TMRestart.EchoCmd
TMRestart.try4:
        CMPI.B    #'4',D5
        BNE.S     TMRestart.try5
TMRestart.ClearResult:
        CLR.W     D7                            ; no major code
        MOVEQ     #0,D6                         ; no minor code
        BRA.W     TMRestart.EchoCmd
TMRestart.try5:
        CMPI.B    #'5',D5
        BNE.S     TMRestart.try6
TMRestart.StartBootMsg:
        BSET      #tmTimer,D7
        BSET      #tmMsgQ,D7
        MOVE.W    #tmSecond,D4
        SWAP      D4                            ; the timer count is in the high word. This replaces the byte count of command B
        LEA       TMRestart.EchoCmd(PC),A6
        JMP       STARTTIMER(PC)                ; start the timer
        ; 6 has no function here. In Apple's source of 1994 it is for the reset of the chips.
TMRestart.try6:
        CMPI.B    #'6',D5
        BNE.S     TMRestart.try7
        BRA.W     TMRestart.EchoCmd
TMRestart.try7:
        CMPI.B    #'7',D5
        BNE.S     TMRestart.tryU
        BSET      #tmNoSleep,D7
        BRA.W     TMRestart.EchoCmd
        ; U, W and Q have no function here.
TMRestart.tryU:
        CMPI.B    #'U',D5
        BNE.S     TMRestart.tryW
        BRA.W     TMRestart.EchoCmd
TMRestart.tryW:
        CMPI.B    #'W',D5
        BNE.S     TMRestart.tryQ
        BRA.W     TMRestart.EchoCmd
TMRestart.tryQ:
        CMPI.B    #'Q',D5
        BNE.S     TMRestart.tryA
        BRA.W     TMRestart.EchoCmd
TMRestart.tryA:
        CMPI.B    #'A',D5
        BNE.S     TMRestart.tryH
TMRestart.ASCIIMode:
        BSET      #tmAscii,D7
        BRA.W     TMRestart.EchoCmd
TMRestart.tryH:
        CMPI.B    #'H',D5
        BNE.S     TMRestart.tryR
TMRestart.HEXMode:
        BCLR      #tmAscii,D7
        BRA.W     TMRestart.EchoCmd
        ; R: send the minor code, then the major code.
TMRestart.tryR:
        CMPI.B    #'R',D5
        BNE.S     TMRestart.tryM
TMRestart.SendResults:
        BCLR      #tmCrLf,D7
        MOVE.L    D6,D0
        MOVEQ     #4,D2
        LEA       TMRestart.sendMajor(PC),A6
        JMP       PutNBytes(PC)
TMRestart.sendMajor:
        BCLR      #tmCrLf,D7
        MOVE.W    D7,D0
        MOVEQ     #2,D2
        LEA       TMRestart.EchoCmd(PC),A6
        JMP       PutNBytes(PC)
        ; M: send the memory, each long word with CR and LF.
TMRestart.tryM:
        CMPI.B    #'M',D5
        BNE.S     TMRestart.tryE
TMRestart.MemDump:
        ASR.W     #2,D4                         ; bytes to long words
        SUBQ.W    #1,D4
        BGE.S     TMRestart.dump
        CLR.W     D4
TMRestart.dump:
        BSET      #tmCrLf,D7
TMRestart.dumpLong:
        MOVE.L    (A4)+,D0
        LEA       TMRestart.dumpNext(PC),A6
        MOVEQ     #4,D2
        JMP       PutNBytes(PC)
TMRestart.dumpNext:
        DBF       D4,TMRestart.dumpLong
        BRA.W     TMRestart.EchoCmd
TMRestart.tryE:
        CMPI.B    #'E',D5
        BNE.S     TMRestart.tryI
TMRestart.EchoOn:
        BSET      #tmEcho,D7
        BRA.W     TMRestart.EchoCmd
TMRestart.tryI:
        CMPI.B    #'I',D5
        BNE.S     TMRestart.tryP
        JMP       StartTest1(PC)
        ; P: send a command to the power chip. The arguments are the command, the number of bytes (0
        ; to 4), and the bytes. The reply is in D6, at the left end, and D7.W has the command and
        ; the number of bytes. If there is a reply, it is the number of bytes of the reply.
        ; The computer gets them with *R. An error of the transfer (A0) is not
        ; in them.
TMRestart.tryP:
        CMPI.B    #'P',D5
        BNE.S     TMRestart.tryT
        MOVEA.L   D5,A3                         ; QUASIPWRMGR changes D5
        MOVEQ     #2,D2
        LEA       TMRestart.gotCmd(PC),A6
        JMP       GetNBytes(PC)
TMRestart.gotCmd:
        MOVE.W    D1,D3                         ; the command and the number of bytes
        TST.B     D3
        BEQ.S     TMRestart.gotBytes            ; no bytes
        CMPI.B    #4,D3
        BLS.S     TMRestart.getBytes            ; 1 to 4 bytes
        LEA       TMRestart.EchoCmd(PC),A6
        JMP       TMRestart.sendError(PC)       ; too many: only the text *ERROR*
TMRestart.getBytes:
        MOVE.B    D3,D2
        ANDI.L    #$FF,D2
        LEA       TMRestart.gotBytes(PC),A6
        JMP       GetNBytes(PC)
TMRestart.gotBytes:
        MOVE.W    D3,D0                         ; QUASIPWRMGR gets its command here
        ; The bytes must be at the left end of D1.
        MOVEQ     #4,D2
        SUB.B     D0,D2
        ASL.B     #3,D2                         ; 8 bits for each byte that is not there
        ASL.L     D2,D1
        LEA       TMRestart.cmdDone(PC),A6
        JMP       QUASIPWRMGR(PC)
TMRestart.cmdDone:
        MOVE.W    D0,D7                         ; the command and the length
        MOVE.L    D1,D6                         ; the reply
        MOVE.L    A3,D5
        BRA.W     TMRestart.EchoCmd
        ; T: do a test. The arguments are the test number, the number of cycles, and the flags. The
        ; user stack pointer keeps the first 2 values, because no other register is free.
TMRestart.tryT:
        CMPI.B    #'T',D5
        BNE.W     TMRestart.tryN                ; next: N
        MOVEQ     #4,D2
        LEA       TMRestart.gotTest(PC),A6
        JMP       GetNBytes(PC)
TMRestart.gotTest:
        MOVEA.L   D1,A2
        MOVE.L    A2,USP
        MOVEQ     #2,D2
        LEA       TMRestart.gotFlags(PC),A6
        JMP       GetNBytes(PC)
TMRestart.gotFlags:
        MOVE.W    D1,D4
        MOVE.W    #$1C,D2                       ; low 4 bits to the flags tmStop, tmLoop, tmPram, tmBoot. The flags of the *T before this one also stay 1
        LSL.L     D2,D1
        OR.L      D1,D7
        BTST      #tmEcho,D7
        BEQ.S     TMRestart.cycle
        MOVE.L    USP,A2
        MOVE.L    A2,D0
        MOVEQ     #4,D2
        LEA       TMRestart.echoFlags(PC),A6
        JMP       PutNBytes(PC)
TMRestart.echoFlags:
        MOVE.W    D4,D0
        MOVEQ     #2,D2
        LEA       TMRestart.cycle(PC),A6
        JMP       PutNBytes(PC)
TMRestart.cycle:
        MOVEQ     #0,D6                         ; no error
        MOVE.L    USP,A2
        MOVE.L    A2,D1
        SWAP      D1                            ; test number
        MOVE.B    #'?',D5                       ; reply if there is no such test. A number of $8000 or more is negative here, and the test does not find it
        CMP.W     MAXTEST(PC),D1
        BGE.W     TMRestart.Invalid
        ASL.W     #1,D1
        LEA       TJump(PC),A5
        MOVE.W    0(A5,D1.W),D1
        LEA       0(A5,D1.W),A5                 ; A5 = the test
        LEA       TMRestart.testDone(PC),A6
        JMP       (A5)
        ; After an error, first send *ERROR*. The routine .sendError changes A1 and A4. Thus the end
        ; address of *1 is lost, and the next cycle of a RAM test goes from A0 to an address in this
        ; ROM.
TMRestart.testDone:
        TST.L     D6
        BEQ.S     TMRestart.countCycle
        LEA       TMRestart.errorSent(PC),A6
        JMP       TMRestart.sendError(PC)
TMRestart.errorSent:
        BTST      #tmLoop,D7
        BEQ.S     TMRestart.NoLoop
TMRestart.ErrLoop:
        LEA       TMRestart.ErrLoop(PC),A6      ; do the defective test again and again
        JMP       (A5)
TMRestart.NoLoop:
        BTST      #tmStop,D7
        BNE.S     TMRestart.testEnd
TMRestart.countCycle:
        MOVE.L    USP,A2                        ; the low word is the number of cycles (0 = 65536)
        MOVE.L    A2,D1
        SUBQ.W    #1,D1
        MOVEA.L   D1,A2
        MOVE.L    A2,USP
        TST.W     D1
        BEQ.S     TMRestart.testEnd             ; the last cycle is complete
        LEA       TMRestart.afterCycle(PC),A6
        JMP       GetChar_MEMTEST(PC)
TMRestart.afterCycle:
        TST.W     D5                            ; input from the port stops the test
        BMI.S     TMRestart.cycle
TMRestart.testEnd:
        MOVE.L    #$540054,D5                   ; T in the 2 words, for the reply
        BRA.W     TMRestart.EchoCmd
        ; N: do a test of the table NJUMP. All is the same as for T, but the first test has the
        ; number $80.
TMRestart.tryN:
        CMPI.B    #'N',D5
        BNE.W     TMRestart.Invalid
        MOVEQ     #4,D2
        LEA       TMRestart.gotNTest(PC),A6
        JMP       GetNBytes(PC)
TMRestart.gotNTest:
        MOVEA.L   D1,A2
        MOVE.L    A2,USP
        MOVEQ     #2,D2
        LEA       TMRestart.gotNFlags(PC),A6
        JMP       GetNBytes(PC)
TMRestart.gotNFlags:
        MOVE.W    D1,D4
        MOVE.W    #$1C,D2                       ; low 4 bits to the flags tmStop, tmLoop, tmPram, tmBoot. The flags of the command before this one also stay 1
        LSL.L     D2,D1
        OR.L      D1,D7
        BTST      #tmEcho,D7
        BEQ.S     TMRestart.cycleN
        MOVE.L    USP,A2
        MOVE.L    A2,D0
        MOVEQ     #4,D2
        LEA       TMRestart.echoNFlags(PC),A6
        JMP       PutNBytes(PC)
TMRestart.echoNFlags:
        MOVE.W    D4,D0
        MOVEQ     #2,D2
        LEA       TMRestart.cycleN(PC),A6
        JMP       PutNBytes(PC)
TMRestart.cycleN:
        MOVEQ     #0,D6                         ; no error
        MOVE.L    USP,A2
        MOVE.L    A2,D1
        SWAP      D1                            ; test number
        MOVE.B    #'?',D5                       ; reply if there is no such test
        ; There is no test for a number below $80. Such a number jumps to a wrong place.
        SUBI.W    #$80,D1
        CMP.W     MAXNTST(PC),D1
        BGE.S     TMRestart.Invalid
        ASL.W     #1,D1
        LEA       NJUMP(PC),A5
        MOVE.W    0(A5,D1.W),D1
        LEA       0(A5,D1.W),A5                 ; A5 = the test
        LEA       TMRestart.testNDone(PC),A6
        JMP       (A5)
TMRestart.testNDone:
        MOVE.L    USP,A2
        MOVE.L    A2,D1
        SWAP      D1                            ; test number
        ; The tests $84 to $86 change the SCC. Give it its values for the test computer again.
        CMPI.W    #$84,D1
        BEQ.S     TMRestart.newSCC              ; the registers of the SCC
        CMPI.W    #$85,D1
        BEQ.S     TMRestart.newSCC              ; the data of the SCC
        CMPI.W    #$86,D1
        BNE.S     TMRestart.checkN              ; not the timers of the SCC
TMRestart.newSCC:
        LEA       TMRestart.checkN(PC),A6
        JMP       InitSCC_MEMTEST(PC)           ; initialize the SCC
TMRestart.checkN:
        TST.L     D6
        BEQ.S     TMRestart.countCycleN         ; no error
        LEA       TMRestart.errorNSent(PC),A6
        JMP       TMRestart.sendError(PC)
TMRestart.errorNSent:
        BTST      #tmLoop,D7
        BEQ.S     TMRestart.checkStopN
TMRestart.foreverN:
        LEA       TMRestart.foreverN(PC),A6     ; do the defective test again and again
        JMP       (A5)
TMRestart.checkStopN:
        BTST      #tmStop,D7
        BNE.S     TMRestart.testNEnd
TMRestart.countCycleN:
        MOVE.L    USP,A2                        ; the low word is the number of cycles (0 = 65536)
        MOVE.L    A2,D1
        SUBQ.W    #1,D1
        MOVEA.L   D1,A2
        MOVE.L    A2,USP
        TST.W     D1
        BEQ.S     TMRestart.testNEnd            ; the last cycle is complete
        LEA       TMRestart.afterCycleN(PC),A6
        JMP       GetChar_MEMTEST(PC)
TMRestart.afterCycleN:
        TST.W     D5                            ; input from the port stops the test
        BMI.W     TMRestart.cycleN
TMRestart.testNEnd:
        MOVE.L    #$4E004E,D5                   ; N in the 2 words, for the reply
        BRA.S     TMRestart.EchoCmd
        ; Not a command: send the letter back.
TMRestart.Invalid:
        CLR.W     D0
        MOVE.B    D5,D0
        LEA       TMRestart.replyDone(PC),A6
        JMP       OutChar(PC)
        ; Send the reply: `*`, the command from the high word of D5, CR, LF.
TMRestart.EchoCmd:
        MOVE.B    #'*',D0
        LEA       TMRestart.sendCmd(PC),A6
        JMP       OutChar(PC)
TMRestart.sendCmd:
        SWAP      D5
        MOVE.B    D5,D0
        SWAP      D5
        LEA       TMRestart.sendCrLf(PC),A6
        JMP       OutChar(PC)
TMRestart.sendCrLf:
        BSET      #tmCrLf,D7
        MOVEQ     #0,D2
        LEA       TMRestart.replyDone(PC),A6
        JMP       PutNBytes(PC)
TMRestart.replyDone:
        BCLR      #tmCrLf,D7
        ; Is there a message to send? With the timer, send it again each second. Without the timer,
        ; send it one time.
TMRestart.Continue:
        BTST      #tmMsgQ,D7
        BEQ.S     TMRestart.NoUnQ
        BTST      #tmTimer,D7
        BEQ.S     TMRestart.NoTimer
        MOVE.W    #tmSecond,D0
        LEA       TMRestart.timerDone(PC),A6
        JMP       CheckTimer(PC)
TMRestart.timerDone:
        TST.W     D0
        BPL.S     TMRestart.NoUnQ               ; the second is not complete
        ; Send the message. The first byte of each text is its length - 1.
        ; The code changes A1 and D4.W. The commands 1 and B must then set them again.
TMRestart.NoTimer:
        LEA       TMRestart.a1Msg(PC),A1
        CLR.W     D4
        MOVE.B    (A1)+,D4
TMRestart.headLoop:
        MOVE.B    (A1)+,D0
        LEA       TMRestart.headNext(PC),A6
        JMP       OutChar(PC)
TMRestart.headNext:
        DBF       D4,TMRestart.headLoop
        BCLR      #tmCrLf,D7
        BSET      #tmAscii,D7                   ; always as digits
        MOVE.L    D6,D0                         ; minor code
        MOVEQ     #4,D2
        LEA       TMRestart.major(PC),A6
        JMP       PutNBytes(PC)
TMRestart.major:
        MOVE.W    D7,D0
        MOVEQ     #2,D2
        LEA       TMRestart.tail(PC),A6
        JMP       PutNBytes(PC)
TMRestart.tail:
        BCLR      #tmAscii,D7                   ; thus a message cancels the command A
        LEA       TMRestart.tailText(PC),A1
        CLR.W     D4
        MOVE.B    (A1)+,D4
TMRestart.tailLoop:
        MOVE.B    (A1)+,D0
        LEA       TMRestart.tailNext(PC),A6
        JMP       OutChar(PC)
TMRestart.tailNext:
        DBF       D4,TMRestart.tailLoop
        BTST      #tmTimer,D7
        BNE.S     TMRestart.NoUnQ
        BCLR      #tmMsgQ,D7                    ; only one time
TMRestart.NoUnQ:
        BRA.W     TMRestart.getCmd
TMRestart.a1Msg:
        DC.B   6,'*APPLE*'
TMRestart.tailText:
        DC.B   4,'*6*',$0D,$0A                  ; 6 = the Macintosh Portable
        ; Send the text *ERROR*. This changes A1 and A4: the arguments of *1 and *L are lost.
TMRestart.sendError:
        MOVEA.L   A6,A4                         ; OutChar returns through A6
        LEA       TMRestart.ErrorMsg(PC),A1
        CLR.W     D1
        MOVE.B    (A1)+,D1
TMRestart.errorLoop:
        MOVE.B    (A1)+,D0
        LEA       TMRestart.errorNext(PC),A6
        JMP       OutChar(PC)
TMRestart.errorNext:
        DBF       D1,TMRestart.errorLoop
        JMP       (A4)
TMRestart.ErrorMsg:
        DC.B  6,'*ERROR*'
GetChar_MEMTEST:
        ; GetChar_MEMTEST. Reads a byte from the modem port, if there is one. Out: D5.W = $8000 for
        ; no input. If not, the high byte has the error bits of the SCC, and the low byte is the
        ; input.
        ; After a `*`, the input is also in the high word of D5, as the command.
        MOVE.W    #-$8000,D5                    ; no input
        BTST      #tmSccOK,D7
        BEQ.S     TMRestart.exit2
        LEA       $FD0000,A2
        BTST      #0,aCtl(A2)                   ; register 0, bit 0: there is input
        BEQ.S     TMRestart.exit2
        MOVE.B    #1,D0                         ; select register 1
        LEA       $FD8000,A2
        MOVE.B    D0,aCtl(A2)
        LEA       $FD0000,A2
        MOVE.B    aCtl(A2),D0
        ANDI.B    #$70,D0                       ; parity, overrun and framing errors
        BEQ.S     TMRestart.CharWaiting
        LEA       $FD8000,A2
        MOVE.B    #$30,aCtl(A2)                 ; command: reset the errors
TMRestart.CharWaiting:
        BCLR      #$F,D5                        ; get the byte
        LSL.L     #8,D0
        OR.W      D0,D5
        LEA       $FD0000,A2
        MOVE.B    aData(A2),D5
        BTST      #tmStar,D7
        BEQ.S     TMRestart.exit2
        MOVE.B    D5,D0
        SWAP      D5                            ; keep the command in the high word
        MOVE.B    D0,D5
        SWAP      D5
TMRestart.exit2:
        JMP       (A6)
CvtAscii:
        ; CvtAscii. Makes a number from a hexadecimal digit in D0.B. Out: D0.W = 0 to 15. A
        ; character below `0` or above `F` gives 0. The routine does not refuse the characters
        ; between `9` and `A`.
        ANDI.W    #$7F,D0
        SUBI.B    #'0',D0
        BMI.S     TMRestart.error               ; below `0`
        CMPI.B    #$16,D0
        BGT.S     TMRestart.error               ; above `F`
        CMPI.B    #9,D0
        BLE.S     TMRestart.exit
        SUBQ.B    #7,D0                         ; `A`-`F`
TMRestart.exit:
        JMP       (A6)
TMRestart.error:
        CLR.W     D0
        JMP       (A6)
GetNBytes:
        ; GetNBytes. Waits for a number of D2.W bytes, or of 2 times D2.W digits. Out: D1.L = the
        ; number. It returns through A5.
        MOVEA.L   A6,A5                         ; GetChar_MEMTEST returns through A6
        MOVEQ     #0,D1
        BTST      #tmAscii,D7
        BEQ.S     TMRestart.adjust
        ASL.W     #1,D2                         ; 2 digits for each byte
TMRestart.adjust:
        SUBQ.W    #1,D2
TMRestart.waitByte:
        LEA       TMRestart.testByte(PC),A6
        JMP       GetChar_MEMTEST(PC)
TMRestart.testByte:
        TST.W     D5
        BMI.S     TMRestart.waitByte            ; no input
        MOVE.B    D5,D0
        BTST      #tmAscii,D7
        BEQ.S     TMRestart.byte                ; numbers as bytes
        LEA       TMRestart.digit(PC),A6
        JMP       CvtAscii(PC)
TMRestart.digit:
        LSL.L     #4,D1
        OR.B      D0,D1
        BRA.S     TMRestart.next
TMRestart.byte:
        LSL.L     #8,D1
        MOVE.B    D0,D1
TMRestart.next:
        DBF       D2,TMRestart.waitByte
        JMP       (A5)
PutNBytes:
        ; PutNBytes. Sends the low D2.W bytes of D0, or 2 times as many digits. With the flag
        ; tmCrLf, CR and LF come after them. It returns through A5, and changes D0-D3.
        MOVEA.L   A6,A5
        MOVE.L    D0,D3
        TST.W     D2
        BEQ.S     TMRestart.crlf                ; only CR and LF
        ; Rotate the first byte of the number to the left end of D3: by (4 - D2) * 8 bits.
        MOVE.W    D2,D1
        MOVEQ     #4,D0
        SUB.W     D1,D0
        MULU.W    #8,D0
        ROL.L     D0,D3
        MOVEQ     #0,D0
        BTST      #tmAscii,D7
        BEQ.S     TMRestart.hex
        ASL.W     #1,D2                         ; 2 digits for each byte
TMRestart.hex:
        SUBQ.W    #1,D2
TMRestart.loop:
        BTST      #tmAscii,D7
        BNE.S     TMRestart.ascii
        ROL.L     #8,D3                         ; next byte
        MOVE.B    D3,D0
        BRA.S     TMRestart.send
TMRestart.ascii:
        ROL.L     #4,D3                         ; next 4 bits
        MOVE.B    D3,D0
        ANDI.B    #$F,D0
        CMPI.B    #$A,D0
        BLT.S     TMRestart.toAscii
        ADDQ.B    #7,D0                         ; `A`-`F`
TMRestart.toAscii:
        ADDI.B    #'0',D0
TMRestart.send:
        LEA       TMRestart.sent(PC),A6
        JMP       OutChar(PC)
TMRestart.sent:
        DBF       D2,TMRestart.loop
TMRestart.crlf:
        BTST      #tmCrLf,D7
        BEQ.S     TMRestart.putDone
        MOVE.B    #$D,D0                        ; CR
        LEA       TMRestart.lf(PC),A6
        JMP       OutChar(PC)
TMRestart.lf:
        MOVE.B    #$A,D0                        ; LF
        LEA       TMRestart.putDone(PC),A6
        JMP       OutChar(PC)
TMRestart.putDone:
        JMP       (A5)
OutChar:
        ; OutChar. Sends the byte in D0 to the modem port, and waits until the SCC has sent all
        ; its bits. It changes D0 and A2.
        LEA       $FD8000,A2
        MOVE.B    #$30,aCtl(A2)                 ; command: reset the errors
        MOVE.B    D0,aData(A2)
TMRestart.wait:
        LEA       $FD8000,A2
        MOVE.W    #1,D0
        MOVE.B    D0,aCtl(A2)                   ; select register 1
        LEA       $FD0000,A2
        BTST      #0,aCtl(A2)                   ; bit 0: all bits of the byte are sent
        BEQ.S     TMRestart.wait
        JMP       (A6)
        ; InitSCC_MEMTEST. Prepares channel A of the SCC for the test computer. If the test jumper
        ; is not there, the routine first makes its pin an output with the value 0. The purpose is
        ; not known.
InitSCC_MEMTEST: LEA       $F70000,A0           ; the VIA
        BTST      #2,vBufB(A0)
        BEQ.S     TMRestart.resetSCC            ; the jumper is there: its pin stays an input
        BSET      #2,vDIRB(A0)
        BCLR      #2,vBufB(A0)                  ; the output is 0
TMRestart.resetSCC:
        LEA       $FD8000,A0
        TST.B     (A0)                          ; a read of channel B, at the write address. The writes below go to channel A
        LEA       TMRestart.PortSetUp(PC),A1
TMRestart.sccPair:
        MOVE.B    (A1)+,D0
        BMI.S     TMRestart.sccEnd
        MOVE.B    D0,aCtl(A0)                   ; the number of the register
        MOVE.B    (A1)+,aCtl(A0)                ; its value
        BRA.S     TMRestart.sccPair
TMRestart.sccEnd:
        BSET      #tmSccOK,D7
        LEA       $FD0000,A0
        MOVE.B    aData(A0),D0                  ; removes an old byte
        LEA       $F70000,A1                    ; the VIA
        MOVE.B    #$3D,vDIRB(A1)                ; the outputs are bits 0 and 2 to 5
        BSET      #vSync,vBufB(A1)              ; the SCC gets its usual clock
        JMP       (A6)
TMRestart.PortSetUp:
        DC.B      9,$C0                         ; reset the full chip
        DC.B      15,0                          ; no interrupts from the inputs
        DC.B      4,$4C                         ; clock / 16, 2 stop bits, no parity
        DC.B      11,$50                        ; the baud rate generator gives the clock
        DC.B      14,0                          ; the generator is off
        DC.B      12,10                         ; its count: 3.672 MHz / 32 / (10 + 2) = 9562 baud
        DC.B      13,0                          ; the high byte of the count
        DC.B      14,1                          ; the generator is on
        DC.B      10,0                          ; the usual form of the data (NRZ)
        DC.B      3,$C1                         ; 8 bits, the receiver is on
        DC.B      5,$EA                         ; 8 bits, the transmitter is on
        DC.B      1,0                           ; no interrupts
        DC.W      -1                            ; the end

;---------------------------------------------------------------------------------------------------
; STARTTIMER                                                                                $001A62
;
; Starts timer 2 of the VIA for the message that comes each second. The timer counts from $FFFF to
; 0: 84 ms. CheckTimer counts 13 of these periods for 1 second.
;
; In:    A6    the return address. The code uses no stack
; Out:   none
; Uses:  A2
; Apple: OS/StartMgr/USTTestMgr.a:2365-2377, 2396-2413 (CheckTimer)
;---------------------------------------------------------------------------------------------------
STARTTIMER:
        LEA       $F70000,A2
        CLR.B     vACR(A2)                      ; timer 2 counts one time
        MOVE.B    #$20,vIER(A2)                 ; no interrupt from timer 2
        MOVE.B    #$FF,vT2C(A2)                 ; the low byte of the count
        MOVE.B    #$FF,vT2CH(A2)                ; starts the timer
        JMP       (A6)
CheckTimer:
        ; CheckTimer. Tests if a number of timer periods is complete, and starts the timer again
        ; after each period. In: D0.W = the periods for the next time, less 1, and the high word of
        ; D4 = the counter. Out: bit 15 of D0.W is 1 if the time is complete.
        BCLR      #15,D0
        LEA       $F70000,A2
        BTST      #5,vIFR(A2)                   ; bit 5: timer 2 is at 0
        BEQ.S     STARTTIMER.exit
        MOVE.B    #$20,vIER(A2)
        MOVE.B    #$FF,vT2C(A2)
        MOVE.B    #$FF,vT2CH(A2)                ; start it again
        SWAP      D4                            ; count one period
        SUBQ.W    #1,D4
        BPL.S     STARTTIMER.store              ; more periods
        MOVE.W    D0,D4                         ; start the count again
        BSET      #15,D0                        ; complete
STARTTIMER.store:
        SWAP      D4
STARTTIMER.exit:
        JMP       (A6)                          ; also if the timer is not at 0
StoreResults:
        ; StoreResults. It does nothing: this ROM does not write the results of commands 0, 4, 5
        ; and 6 into the parameter RAM.
        JMP       (A6)
ClkSendByte:
        ; ClkSendByte. It does nothing: the Portable has no clock chip on the VIA. ClkWpOff still
        ; calls it.
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; WrXByte                                                                                   $001AB8
;
; Writes one byte into the parameter RAM, without RAM or stack. The address is that of the power
; chip, 0 to $7F, and not that of _WriteXPRam.
;
; In:    D1.B  the address in the power chip
;        D2.B  the byte
;        A6    the return address
; Out:   A0.W  0 = no error, or the error of the power chip. The condition codes are set from it
; Uses:  D0-D3, D5, A0, A1, A3, A5, A6
; Apple: OS/StartMgr/USTPram.a:1305-1311 (later, for each type of parameter RAM), and
;        OS/IoPrimitives/ClockPRAMPrimitives.a:751-786 (PMGRWrXByte, the same task)
;---------------------------------------------------------------------------------------------------
WrXByte:
        MOVEA.L   A6,A3
        MOVE.W    #xPramWrite*256+3,D0          ; write, with 3 bytes: the address, the number of bytes, the byte
        ANDI.W    #$7F,D1
        LSL.L     #8,D1
        MOVE.B    #1,D1                         ; 1 byte
        LSL.L     #8,D1
        MOVE.B    D2,D1
        LSL.L     #8,D1                         ; the 3 bytes are at the left end of D1
        LEA       WrXByteDone(PC),A6
        JMP       QUASIPWRMGR(PC)
WrXByteDone:
        JMP       (A3)

;---------------------------------------------------------------------------------------------------
; RDXBYTE                                                                                   $001AD8
;
; Reads one byte from the parameter RAM, without RAM or stack. The address is that of the power
; chip, 0 to $7F.
;
; In:    D1.B  the address in the power chip
;        A6    the return address
; Out:   D1.L  the byte
;        A0.W  0 = no error, or the error of the power chip
; Uses:  D0-D3, D5, A0, A1, A3, A5, A6
;---------------------------------------------------------------------------------------------------
RDXBYTE:
        MOVEA.L   A6,A3
        MOVE.W    #xPramRead*256+2,D0           ; read, with 2 bytes: the address and the number of bytes
        ANDI.W    #$7F,D1
        LSL.L     #8,D1
        MOVE.B    #1,D1                         ; 1 byte
        LSL.L     #8,D1
        LSL.L     #8,D1                         ; the 2 bytes are at the left end of D1
        LEA       RDXBYTE.haveByte(PC),A6
        JMP       QUASIPWRMGR(PC)
RDXBYTE.haveByte:
        MOVEQ     #$18,D0                       ; the byte is at the left end
        LSR.L     D0,D1
        JMP       (A3)

;---------------------------------------------------------------------------------------------------
; ClkWpOff                                                                                  $001AFA
;
; Code for the clock chip of the older machines: it removes the write protection of the parameter
; RAM. No code of this ROM calls it, and it has no effect. ClkSendByte does nothing, and bit 2 of
; port B, which here is an input for the test jumper, was the enable line of the clock chip.
;
; In:    A6    the return address
; Out:   none
; Uses:  D1, D2, A0, A5, A6
;---------------------------------------------------------------------------------------------------
ClkWpOff:
        MOVEA.L   A6,A5
        MOVEQ     #$35,D1                       ; the command
        MOVEQ     #$55,D2                       ; the value: bit 7 = 0 permits the writes
        LEA       $F70000,A0
        BCLR      #vRTCEnb,vBufB(A0)            ; bit 2 of port B
        LEA       ClkWpOff.cmdSent(PC),A6
        JMP       ClkSendByte(PC)
ClkWpOff.cmdSent:
        MOVE.W    D2,D1
        LEA       ClkWpOff.valueSent(PC),A6
        JMP       ClkSendByte(PC)
ClkWpOff.valueSent:
        LEA       $F70000,A0
        BSET      #vRTCEnb,vBufB(A0)
        JMP       (A5)

;---------------------------------------------------------------------------------------------------
; QUASIPWRMGR                                                                               $001B28
;
; Sends a command to the power chip and gets its reply, without RAM or stack. PMGROP does the same
; for the running system, with a block in RAM. The transfer uses port A of the VIA for the bytes,
; and 2 bits of port B: vPMreq for the request, and vPMack for the answer of the chip. A 0 is active
; for the 2 bits.
;
; One byte to the chip: the byte goes to port A, then vPMreq goes to 0. The chip answers with vPMack
; = 0. Then vPMreq goes to 1, and the chip answers with vPMack = 1. One byte from the chip: the chip
; puts the byte on port A and sets vPMack to 0. The code sets vPMreq to 0 and reads the byte. The
; chip sets vPMack to 1, and the code sets vPMreq to 1. The bytes to the chip are the command, the
; number of data bytes, and the data. The reply has the command, the number of data bytes, and the
; data. Only a command with bit 3 = 1 has a reply.
;
; In:    D0.W  the command in the high byte, the number of data bytes in the low byte: 0 to 4
;        D1.L  the data bytes. The first one is at the left end
;        A6    the return address
; Out:   A0.W  0 = no error, or an error: $CD38 = the chip is not ready, $CD37 = no reply, $CD36 and
;              $CD35 = in a send, $CD34 and $CD33 = in a reply. The condition codes are set from it
;        D0.W  no change without a reply. After a reply, the first byte and the number of data
;              bytes: not more than 4
;        D1.L  the reply. The first byte is at the left end
; Uses:  D0-D3, D5, A0, A1, A5, A6
; Apple: OS/StartMgr/USTTestMgr.a:2673-2700 (only the description, the code is not there), and
;        OS/StartMgr/USTStartUp.a:1850-1923 (USTPMGRSendCommand, a later form of the send part)
; Doc:   Developer Note of the Macintosh Portable, chapter 3, the errors of the power chip
;---------------------------------------------------------------------------------------------------
QUASIPWRMGR:
        MOVEA.L   A6,A5                         ; A6 is for the calls below
        MOVE.W    SR,D5                         ; the high word of D5 keeps SR
        SWAP      D5
        LEA       $F70000,A1                    ; A1 = the VIA
        MOVE.B    #$10,vIER(A1)                 ; disable the interrupt of the power chip (CB1)
        TST.W     $FE0000                       ; the read sets the processor to its normal speed
        MOVE.B    #$FF,vDIRA(A1)
        MOVE.B    vBufA(A1),D2                  ; the high word of D2 keeps the output byte of port A
        SWAP      D2
        MOVE.W    #1,D2                         ; try the first byte 2 times
        ; Wait until the chip is ready: vPMack is 1, and all lines of port A are 1. The interrupts
        ; are on in this time, if the caller had them on.
QUASIPWRMGR.try:
        CLR.B     vDIRA(A1)                     ; port A: 8 inputs
        SWAP      D5
        MOVE.W    D5,SR
        SWAP      D5
        MOVE.W    #$438,D5                      ; 1,081 times
QUASIPWRMGR.ready:
        BTST      #vPMack,vBufB(A1)
        BEQ.S     PwrChipBusy                   ; the chip is busy
        CMPI.B    #$FF,vBufA(A1)
        BEQ.S     QUASIPWRMGR.sendCmd           ; ready
PwrChipBusy:
        DBF       D5,QUASIPWRMGR.ready
        MOVEA.W   #pmBusyErr,A0                 ; $CD38: the chip is never ready
        BRA.W     QUASIPWRMGR.end               ; the end
        ; Send the command. The high byte of D0 has it. After an error, try it one more time.
QUASIPWRMGR.sendCmd:
        ORI.W     #$300,SR                      ; no interrupts of levels 1 to 3 in the transfer
        ROL.W     #8,D0                         ; the command is in the low byte now
        MOVE.B    D0,D5
        LEA       QUASIPWRMGR.cmdSent(PC),A6
        JMP       QUASIPWRMGR.sendByte(PC)
QUASIPWRMGR.cmdSent:
        BEQ.S     QUASIPWRMGR.sendCount         ; the chip has it
        ROR.W     #8,D0                         ; the 2 bytes of D0 as before
        DBF       D2,QUASIPWRMGR.try
        BRA.W     QUASIPWRMGR.end
        ; Send the number of data bytes, then the data.
QUASIPWRMGR.sendCount:
        CLR.W     D2
        ROL.W     #8,D0                         ; the low byte: the number of data bytes
        MOVE.B    D0,D2
        MOVE.B    D0,D5
        LEA       QUASIPWRMGR.countSent(PC),A6
        JMP       QUASIPWRMGR.sendByte(PC)
QUASIPWRMGR.countSent:
        BNE.S     QUASIPWRMGR.end               ; an error
        SUBQ.W    #1,D2
        BMI.S     QUASIPWRMGR.isReply           ; no data
QUASIPWRMGR.sendData:
        ROL.L     #8,D1                         ; the next byte from the left end
        MOVE.B    D1,D5
        LEA       QUASIPWRMGR.dataSent(PC),A6
        JMP       QUASIPWRMGR.sendByte(PC)
QUASIPWRMGR.dataSent:
        BNE.S     QUASIPWRMGR.end               ; an error
        DBF       D2,QUASIPWRMGR.sendData
        ; Bit 3 of the command is 1: wait for the reply.
QUASIPWRMGR.isReply:
        BTST      #8+3,D0
        BEQ.S     QUASIPWRMGR.leftEnd           ; no reply
        MOVE.L    #$2D690,D3                    ; 186,000 times
QUASIPWRMGR.waitReply:
        BTST      #vPMack,vBufB(A1)
        BEQ.S     QUASIPWRMGR.getReply          ; the first byte is there
        SUBQ.L    #1,D3
        BNE.S     QUASIPWRMGR.waitReply
        MOVEA.W   #pmReplyTOErr,A0              ; $CD37: no reply
        BRA.S     QUASIPWRMGR.end
QUASIPWRMGR.getReply:
        CLR.W     D2
        LEA       QUASIPWRMGR.gotFirst(PC),A6
        JMP       QUASIPWRMGR.getByte(PC)
QUASIPWRMGR.gotFirst:
        BNE.S     QUASIPWRMGR.end               ; an error
        MOVE.B    D5,D0                         ; the first byte of the reply, in the place of the command
        LEA       QUASIPWRMGR.gotCount(PC),A6
        JMP       QUASIPWRMGR.getByte(PC)
QUASIPWRMGR.gotCount:
        BNE.S     QUASIPWRMGR.end               ; an error
        ROL.W     #8,D0
        MOVE.B    D5,D0                         ; the number of data bytes
        ; D1 has space for 4 bytes. The code does not read the other bytes.
        CMPI.B    #4,D0
        BLS.S     QUASIPWRMGR.haveCount
        MOVE.B    #4,D0
QUASIPWRMGR.haveCount:
        MOVE.B    D0,D2
        SUBQ.B    #1,D2
        BMI.S     QUASIPWRMGR.good              ; no data: D1 does not change
QUASIPWRMGR.getData:
        LEA       QUASIPWRMGR.gotData(PC),A6
        JMP       QUASIPWRMGR.getByte(PC)
QUASIPWRMGR.gotData:
        BNE.S     QUASIPWRMGR.end               ; an error
        ROL.L     #8,D1                         ; the bytes go into D1 from the right
        MOVE.B    D5,D1
        DBF       D2,QUASIPWRMGR.getData
        ; Move the bytes in D1 to the left end. Without a reply this puts the data of the caller at
        ; the left end, after the rotations above.
QUASIPWRMGR.leftEnd:
        MOVEQ     #4,D2
        SUB.B     D0,D2
        ASL.B     #3,D2                         ; 8 bits for each byte that is not there
        ASL.L     D2,D1
QUASIPWRMGR.good:
        SUBA.L    A0,A0                         ; no error
        ; At the end, port A gets its output byte back, then all its lines are inputs. The MOVEQ at
        ; $001C16 clears this copy in D2. Then the byte is 0, the same as after InitVIA. The
        ; interrupt of the power chip is on after this, also if it was off before.
QUASIPWRMGR.end:
        MOVE.B    #$FF,vDIRA(A1)
        SWAP      D2
        MOVE.B    D2,vBufA(A1)
        CLR.B     vDIRA(A1)
        MOVE.B    #$90,vIER(A1)
        SWAP      D5
        MOVE.W    D5,SR                         ; SR of the caller
        CMPA.W    #0,A0                         ; the condition codes for the caller
        JMP       (A5)
        ; Send the byte in D5 to the chip. In: A6 = the return address. Out: A0 = 0 or the error,
        ; with the condition codes. D5 changes.
QUASIPWRMGR.sendByte:
        SUBA.L    A0,A0                         ; no error
        MOVE.B    #$FF,vDIRA(A1)                ; port A: 8 outputs
        MOVE.B    D5,vBufA(A1)
        MOVE.W    #$1CC,D5                      ; 461 times
        BCLR      #vPMreq,vBufB(A1)             ; the byte is there
QUASIPWRMGR.taken:
        BTST      #vPMack,vBufB(A1)
        BEQ.S     QUASIPWRMGR.release           ; the chip has it
        DBF       D5,QUASIPWRMGR.taken
        MOVEA.W   #pmSendStartErr,A0            ; $CD36: the chip did not start the answer
        BRA.S     QUASIPWRMGR.byteEnd
QUASIPWRMGR.release:
        MOVE.W    #$40,D5                       ; 65 times
        BSET      #vPMreq,vBufB(A1)             ; the request is off
QUASIPWRMGR.released:
        BTST      #vPMack,vBufB(A1)
        BNE.S     QUASIPWRMGR.byteEnd           ; the chip is ready for the next byte
        DBF       D5,QUASIPWRMGR.released
        MOVEA.W   #pmSendEndErr,A0              ; $CD35: the chip did not end the answer
QUASIPWRMGR.byteEnd:
        BSET      #vPMreq,vBufB(A1)
        CLR.B     vDIRA(A1)                     ; port A: 8 inputs
        CMPA.W    #0,A0                         ; the condition codes for the return
        JMP       (A6)
        ; Get a byte from the chip into D5. In: A6 = the return address. Out: A0 = 0 or the error,
        ; with the condition codes.
QUASIPWRMGR.getByte:
        SUBA.L    A0,A0                         ; no error
        CLR.B     vDIRA(A1)                     ; port A: 8 inputs
        MOVE.W    #$40,D5                       ; 65 times
QUASIPWRMGR.offered:
        BTST      #vPMack,vBufB(A1)
        BEQ.S     QUASIPWRMGR.take              ; a byte is there
        DBF       D5,QUASIPWRMGR.offered
        MOVEA.W   #pmRecvStartErr,A0            ; $CD34: the chip did not start
        BRA.S     QUASIPWRMGR.byteEnd
QUASIPWRMGR.take:
        SWAP      D0                            ; the high word of D0 is free
        BCLR      #vPMreq,vBufB(A1)             ; the code takes the byte
        MOVE.W    #$40,D5
        MOVE.B    vBufA(A1),D0
QUASIPWRMGR.takenBack:
        BTST      #vPMack,vBufB(A1)
        BNE.S     QUASIPWRMGR.haveByte          ; the chip has the answer
        DBF       D5,QUASIPWRMGR.takenBack
        MOVEA.W   #pmRecvEndErr,A0              ; $CD33: the chip did not end
QUASIPWRMGR.haveByte:
        MOVE.B    D0,D5
        SWAP      D0
        BRA.S     QUASIPWRMGR.byteEnd

;---------------------------------------------------------------------------------------------------
; STPWRMGR                                                                                  $001CC4
;
; QUASIPWRMGR for a caller that has a stack. It keeps more registers and returns with RTS. No code
; of this ROM calls it.
;
; In:    D0.W  the command in the high byte, the number of data bytes in the low byte
;        D1.L  the data bytes. The first one is at the left end
; Out:   D0.W, D1.L  as QUASIPWRMGR
; Uses:  D0, D1. An error is only in the condition codes, because A0 gets its old value back
;---------------------------------------------------------------------------------------------------
STPWRMGR:
        MOVEM.L   D2-D5/A0-A6,-(SP)
        LEA       STPWRMGR.back(PC),A6
        JMP       QUASIPWRMGR(PC)
STPWRMGR.back:
        MOVEM.L   (SP)+,D2-D5/A0-A6
        RTS
