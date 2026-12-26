; 001BDE-SelfTest.s
; Power-on self-test and the test monitor (OS/StartMgr/USTStartUp.a, USTTestMgr.a)
; $001BDE-$0025CC
;
; StartTest1 is the first large step after a reset. It makes sure that the ROM, the start of the RAM
; and the address lines are good, and then goes to StartInit1. The larger part of the module is the
; Test Manager. A test computer or a program can test the RAM and the ROM with it. The tests of the
; ROM and the RAM are in the next file, 0025CC-ClockPRAM.s.
;
; THE ORDER. The code is the number of the error in D7.
;
;     test ROM at $F80000    if it is there, it gets control
;     VIA                    code 6, see below
;     test connection        PA0 of the VIA is 0: a test computer has control, or the burn-in tests
;     ROM checksum           code 1
;     SCSI chip, SWIM        no code
;     RAM, 4 reads           no test, see below
;     data bus               code $E
;     RAM below $400         code 2
;     size of the RAM        no code
;     address lines          code 5
;     RAM bank A, bank B     codes 3 and 4
;
; The last line is RamTest. StartInit1 calls it for the screen, before the beep, and at a cold start
; for the RAM below $40000. At a cold start, BootRetry calls it for the other RAM.
;
; This ROM has 2 more steps than the first SE. ReadRAMBanks reads 1 long in each of the 4 MB, before
; the first test of the RAM. The jump to it replaces 12 bytes of the first ROM, and the routine is
; in 03D000-SonyDriver2.s. The purpose of the reads is not known. The other step is for a Classic
; with a test connection: if its parameter RAM has a key, the tests in 03E9F6-BurnIn.s start.
;
; The tests of the VIA, the SCSI chip and the SWIM only look for an exception, with the flag tmExcp.
; But StartTest1 copies the vectors for these exceptions to the RAM only after its tests. Thus after
; power-on, these 3 tests find no error.
;
; REGISTERS. The RAM can be defective. Thus the code keeps its data in registers and uses no stack.
; A test returns with JMP (A6). RamTest and TestManager are different: they use the stack.
;
;     D7     low word: the major code. High word: the flags, tmMsgQ to tmBoot
;     D6     the minor code: 0 = good, if not, usually a mask of the bad data lines
;     A0, A1 start and end of the RAM to test
;
; HOW A RESULT GETS OUT. After an error in the start-up, Error1Handler shows D7 and D6 with the Sad
; Mac and then starts the serial Test Manager. With the test connection, there is no Sad Mac. If the
; connection is there and all tests are good, the Macintosh does not start. It sends a message about
; each second.
;
; THE TEST MANAGER has 2 entries. They use the same tests, from the table TJump:
;
;     TMRestart     It gets commands from the modem port at 9600 baud. *R sends the 2 codes, *T does
;                   a test, and *G calls a program. It keeps no data in the RAM.
;     TestManager   The trap $A06B, for a program. It returns no result. With the flag tmPram it
;                   writes D7, D6, a mark and a sum to bytes 240-251 of the parameter RAM.
;
; WHERE TO START. Read StartTest1, then the command list at TMRestart.
;
; FAULTS. TMRestart and TMPutNBytes have faults.

;---------------------------------------------------------------------------------------------------
; StartTest1                                                                                $001BDE
;
; The power-on tests, the code after StartBoot. The order is: VIA, ROM checksum, SCSI chip,
; SWIM, data bus, first 1024 bytes of RAM, size of RAM, address lines. `RamTest` does the test of
; the other RAM.
;
; If all tests are good, the routine copies the exception vectors to RAM and goes to `StartInit1`.
; After an error it goes to the Sad Mac. If something connects PA0 of the VIA to 0, the Macintosh
; does not start. It goes to the Test Manager, which gets commands from a test computer, or to the
; burn-in tests. In the SE, the test connection is from PA0 to PA1.
;
; Until the end of the RAM tests the code uses no stack. Each test returns through A6. D7 has flags
; in the high word and the major error code in the low word.
;
; In:    none
; Out:   to StartInit1: A6 = end of RAM, SP = $400, D6 = D7 = 0
; Uses:  all registers, SR
;---------------------------------------------------------------------------------------------------
StartTest1:
        MOVE.W    #$2700,SR
        MOVEA.W   #$2000,SP
        MOVEQ     #0,D7                         ; no flags, no error
        MOVEQ     #0,D6                         ; no minor code
        ; Is there a test ROM at $F80000? It starts with $55AAAA55 and the address of its code.
        MOVE.L    #tstRomSign,D1
        MOVE.L    DiagROM,D0
        CMP.L     D1,D0
        BNE.S     StartTest1.noTestRom
        MOVEM.L   DiagROM,D0/A0                 ; A0 = its address
        JMP       (A0)
        ; Test 6: the VIA. The only test is the flag tmExcp. But after power-on, no handler can set
        ; it here, because the vectors of MEMTEST are not in RAM yet (see TstBusError).
StartTest1.noTestRom:
        BCLR      #tmBusErrOK,D7
        MOVEQ     #0,D1
        MOVE.W    #tmErrVIA1,D7
        LEA       VBase,A1
        MOVE.B    #$18,vDIRA(A1)                ; outputs: PA3 and PA4. The SE has PA0 and PA3
        MOVE.B    vBufA(A1),D0
        BSET      #vSync,D0                     ; PA3 = 1: in the SE, no clock from the modem port
        MOVE.B    D0,vBufA(A1)
        BTST      #tmExcp,D7
        BNE.W     Error1Handler
        ; Find the test connection. PA0 is an input here, and it is 0 only if the connection is
        ; there.
        LEA       VBase,A2
        BCLR      #0,vDIRA(A2)                  ; PA0 = input
        BTST      #0,vBufA(A2)
        BNE.S     StartTest1.rom                ; PA0 = 1: no test connection
        BSET      #tmTest,D7                    ; the connection is there
        ; The next routine reads the parameter RAM, and does not come back if it has the key of the
        ; burn-in tests. It uses the clock chip, thus port B gets its directions first.
        MOVE.B    vDIRB(A2),D0
        ORI.B     #$47,D0                       ; outputs: the 3 lines of the clock chip, and PB6
        MOVE.B    D0,vDIRB(A2)
        MOVE.B    #$FF,(A2)                     ; all 1: the clock chip is not selected
        LEA       StartTest1.rom(PC),A6
        JMP       eBurnInCheck.L
StartTest1.rom:
        MOVE.W    #tmErrROM,D7                  ; test 1: ROM checksum
        LEA       StartTest1.romDone(PC),A6
        JMP       StartUpROMTest(PC)
StartTest1.romDone:
        TST.L     D6                            ; D6 = 0: no error
        BNE.W     Error1Handler
        ; Read 1 register of the SCSI chip and 2 of the disk chip. Again, the test is that no
        ; exception occurs. These tests have no major code. The exception gives the code.
        CLR.W     D7
        LEA       MacSCSIBase,A2
        MOVE.B    sICR(A2),D0
        BTST      #tmExcp,D7
        BNE.W     Error1Handler
        LEA       DBase,A2
        TST.B     q7L(A2)
        MOVE.B    q6H(A2),D0
        BTST      #tmExcp,D7
        BNE.W     Error1Handler
        ; This is a patch in the place of 12 bytes of the ROM of the first SE. ReadRAMBanks reads
        ; the RAM, sets the error code tmErrData, and then goes to DataBusTest. A6 points to the
        ; word below. ReadRAMBanks adds the word to A6 to find DataBusTest. The test returns to
        ; .dataDone.
        LEA       StartTest1.testOffset(PC),A6
        JMP       eReadRAMBanks.L
StartTest1.testOffset:
        DC.W      DataBusTest-StartTest1.dataDone
StartTest1.dataDone:
        TST.L     D6
        BNE.W     Error1Handler
        BTST      #tmExcp,D7
        BNE.W     Error1Handler
        ; Test 2: the RAM from 0 to $400, for the exception vectors and the stack.
        MOVE.W    #tmErrRAMX,D7
        SUBA.L    A0,A0                         ; A0 = start
        LEA       $400,A1                       ; A1 = end
        LEA       StartTest1.ramDone(PC),A6
        JMP       Mod3Test(PC)
StartTest1.ramDone:
        TST.L     D6
        BNE.W     Error1Handler
        BTST      #tmExcp,D7
        BNE.W     Error1Handler
        CLR.W     D7                            ; find the size of the RAM
        LEA       StartTest1.sizeDone(PC),A6
        JMP       SizeMem(PC)
StartTest1.sizeDone:
        MOVEA.L   D6,SP                         ; end of RAM: SP keeps it
        MOVEQ     #0,D6
        MOVE.W    #tmErrAddr,D7                 ; test 5: address lines
        LEA       StartTest1.addrDone(PC),A6
        JMP       AddrLineTest(PC)
StartTest1.addrDone:
        TST.L     D6
        BNE.W     Error1Handler
        CLR.W     D7
        BTST      #tmTest,D7
        BNE.S     StartTest1.jumper             ; the connection is there: do not start
        ; No error. From here on, the code can use the stack and exceptions.
        MOVEA.L   SP,A6                         ; A6 = end of RAM
        MOVEA.W   #$400,SP
        LEA       MEMTEST(PC),A0
        SUBA.L    A1,A1                         ; vectors 0-63
        MOVE.W    #$40,D0
        SUBQ.W    #1,D0
StartTest1.vector:
        MOVE.L    (A0)+,(A1)+
        DBF       D0,StartTest1.vector
        JMP       StartInit1(PC)
        ; With the test connection: send the message "no error" one time each second, and wait for
        ; commands.
StartTest1.jumper:
        BSET      #tmMsgQ,D7
        BSET      #tmTimer,D7
        TST.W     D7
        BNE.S     StartTest1.10                 ; does not occur: the code at the start of this step clears D7.W
        MOVE.L    #$87654321,D6                 ; minor code for "good"
StartTest1.10:
        MOVE.W    #tmSecond,D4                  ; TMCheckTimer counts 12 down to -1: 13 periods of 84 ms
        SWAP      D4
        LEA       StartTest1.11(PC),A6
        JMP       TMStartTimer(PC)
StartTest1.11:
        JMP       TMRestart(PC)

;---------------------------------------------------------------------------------------------------
; RamTest                                                                                   $001D3E
;
; Tests a part of the RAM. `StartInit1` calls it for the end of the RAM, with the screen. At a cold
; start, it also calls it for the RAM below $40000, and `BootRetry` calls it for the other RAM.
; After an error the Sad Mac comes and the routine does not return.
;
; The routine divides the RAM into 2 parts, A and B, at $80000 or $200000, and does one test for
; each part. Thus the major code gives the defective part. In the SE, the parts are the 2 banks.
;
; In:    A0    start
;        A1    end
;        A6    end of RAM, for the position of bank B
; Out:   none
; Uses:  none
;---------------------------------------------------------------------------------------------------
RamTest:
        MOVEM.L   D0-A6,-(SP)
        MOVE.W    SR,-(SP)
        MOVEQ     #0,D7
        MOVE.W    #$2700,SR
        MOVE.L    A6,D0
        LEA       $80000,A2                     ; A2 = start of bank B, if the RAM is 1 MB or less
        CMPI.L    #$100000,D0
        BLE.S     RamTest.banks
        LEA       $200000,A2                    ; more than 1 MB: part A has 2 MB
RamTest.banks:
        CMPA.L    A0,A1
        BLE.S     RamTest.exit                  ; empty
        MOVEQ     #0,D6
        MOVE.W    #tmErrRAMA,D7
        CMPA.L    A1,A2
        BGE.S     RamTest.4                     ; all in A
        CMPA.L    A0,A2
        BLE.S     RamTest.bankB                 ; all in B
        MOVEM.L   A0-A2,-(SP)
        MOVEA.L   A2,A1                         ; only the part in A
        LEA       RamTest.bankADone(PC),A6
        JMP       Mod3Test(PC)
RamTest.bankADone:
        TST.L     D6
        BNE.S     Error1Handler
        MOVEM.L   (SP)+,A0-A2
        MOVEA.L   A2,A0                         ; then the part in B
RamTest.bankB:
        MOVE.W    #tmErrRAMB,D7
RamTest.4:
        LEA       RamTest.done(PC),A6
        JMP       Mod3Test(PC)
RamTest.done:
        TST.L     D6
        BNE.S     Error1Handler
RamTest.exit:
        MOVE.W    (SP)+,SR
        MOVEM.L   (SP)+,D0-A6
        RTS

;---------------------------------------------------------------------------------------------------
; Error1Handler                                                                             $001DA2
;
; The start-up tests and RamTest go here after an error. With the test connection, the Test Manager
; starts directly. Without it, the Sad Mac comes first.
;
; In:    D7    flags and major code
;        D6    minor code
; Out:   does not return
; Uses:  all registers
; Name:  Apple, USTPostProc.a:171
;---------------------------------------------------------------------------------------------------
Error1Handler:
        BTST      #tmTest,D7
        BNE.S     Error1Handler.1
        JMP       CritErr(PC)
Error1Handler.1:
        JMP       TMRestart(PC)

;---------------------------------------------------------------------------------------------------
; TestManager                                                                               $001DB0
;
; Does the tests of the ROM for a program. The request is a record: a word of flags, a byte with the
; test number, a byte with the number of cycles, and 2 RAM addresses, start and end.
;
;  0  do the request
;  1  no function
;  2  set the interrupts off
;  3  start the serial Test Manager
;  4  as 0, but the values are in registers
;  5  as 0, but the test number is a mask of the tests
;  6  as 4, but the test number is a mask of the tests
;
; The flags of the request are `tmStop`, `tmLoop`, `tmPram` and `tmBoot`.
;
; The program gets no result: the routine puts all registers back. It can only find the result in
; the parameter RAM, after a request with `tmPram`.
;
; In:    D0.W  command
;        A0    the request, for commands 0 and 5
;        D7, A0, A1, D6 = 0  the values, for commands 4 and 6
; Out:   none
; Uses:  none. Command 2: SR = $2700
; Apple: OS/StartMgr/USTTestMgr.a:329-647
;---------------------------------------------------------------------------------------------------
TestManager:
        MOVEM.L   D0-A6,-(SP)
        MOVE.W    SR,-(SP)
        MOVE.W    #$2700,SR                     ; interrupts off
        TST.W     D0
        BEQ.S     TestManager.request           ; 0: do a request
        SUBQ.W    #1,D0
        BEQ.W     TMLeave                       ; 1: no function
        SUBQ.W    #1,D0
        BEQ.W     TMIntsOff                     ; 2: interrupts off
        SUBQ.W    #1,D0
        BEQ.W     TMSerial                      ; 3: serial Test Manager
        SUBQ.W    #1,D0
        BEQ.S     TestManager.registers         ; 4: values in registers
        SUBQ.W    #1,D0
        BEQ.W     TestManager.maskRequest       ; 5: mask of tests
        SUBQ.W    #1,D0
        BEQ.W     TMMaskCycle                   ; 6: mask, values in registers
        BRA.W     TMLeave
TestManager.request:
        MOVEQ     #0,D6                         ; no error
        MOVE.L    (A0),D7                       ; flags, test number, cycles
        MOVEA.L   tmReqHigh(A0),A1
        MOVEA.L   tmReqLow(A0),A0
TestManager.registers:
        MOVE.W    D7,D1
        LSR.W     #8,D1                         ; test number
        CMP.W     NumCritTests(PC),D1
        BGE.W     TMLeave                       ; no such test
        ASL.W     #1,D1
        LEA       TJump(PC),A5
        MOVE.W    0(A5,D1.W),D1
        LEA       0(A5,D1.W),A5                 ; A5 = the test
        ; Do the test until all cycles are complete. The low byte of D7 is the counter. The RAM size
        ; test gives the size in D6, and the code here takes it as an error.
TestManager.cycle:
        LEA       TestManager.testDone(PC),A6
TMCallTest:
        JMP       (A5)
TestManager.testDone:
        TST.L     D6
        BEQ.S     TestManager.nextCycle
        BTST      #tmLoop,D7
        BEQ.S     TestManager.checkStop
TestManager.forever:
        LEA       TestManager.forever(PC),A6    ; do the defective test again and again
        JMP       (A5)
TestManager.checkStop:
        BTST      #tmStop,D7
        BNE.S     TMTestsDone
TestManager.nextCycle:
        SUBQ.B    #1,D7
        BNE.S     TestManager.cycle
TMTestsDone:
        BTST      #tmPram,D7
        BEQ.S     TestManager.noStore
        LEA       TestManager.noStore(PC),A6
        JMP       TMStoreResults(PC)            ; write D6 and D7 to the parameter RAM
TestManager.noStore:
        BTST      #tmBoot,D7
        BEQ.W     TMLeave
        RESET                                   ; reset the chips
        MOVEA.L   $0004,A0                      ; vector 1: start address of the ROM
        JMP       (A0)
TestManager.maskRequest:
        MOVEQ     #0,D6
        MOVE.L    (A0),D7
        MOVEA.L   tmReqHigh(A0),A1
        MOVEA.L   tmReqLow(A0),A0
TMMaskCycle:
        ; Commands 5 and 6: bits 8-15 of D7 are the tests 0-7. Do each test that has its bit, in
        ; this order.
        BTST      #8,D7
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
        BNE.W     TMMaskError
TestManager.test3:
        BTST      #$B,D7
        BEQ.S     TestManager.test4
        MOVEQ     #3,D1
        LEA       TestManager.done3(PC),A6
        BRA.S     TMMaskTest
TestManager.done3:
        TST.L     D6
        BNE.W     TMMaskError
TestManager.test4:
        BTST      #$C,D7
        BEQ.S     TestManager.test5
        MOVEQ     #4,D1
        LEA       TestManager.done4(PC),A6
        BRA.S     TMMaskTest
TestManager.done4:
        TST.L     D6
        BNE.W     TMMaskError
TestManager.test5:
        BTST      #$D,D7
        BEQ.S     TestManager.test6
        MOVEQ     #5,D1
        LEA       TestManager.done5(PC),A6
        BRA.S     TMMaskTest
TestManager.done5:
        TST.L     D6
        BNE.W     TMMaskError
TestManager.test6:
        BTST      #$E,D7
        BEQ.S     TestManager.test7
        MOVEQ     #6,D1
        LEA       TestManager.done6(PC),A6
        BRA.S     TMMaskTest
TestManager.done6:
        TST.L     D6
        BNE.W     TMMaskError
TestManager.test7:
        BTST      #$F,D7
        BEQ.S     TMMaskNext
        MOVEQ     #7,D1
        LEA       TestManager.done7(PC),A6
        BRA.S     TMMaskTest
TestManager.done7:
        TST.L     D6
        BNE.S     TMMaskError
        BRA.S     TMMaskNext

;---------------------------------------------------------------------------------------------------
; TMMaskTest                                                                                $001EF6
;
; Starts one test for `TestManager`, commands 5 and 6. The code after it is the end of these
; commands: `TMMaskError` after an error, `TMMaskNext` after a cycle.
;
; In:    D1.W  test number, 0-7
;        A6    return address of the test
; Out:   A5    the test
; Uses:  D0-D6, A0-A5
; Name:  ours
;---------------------------------------------------------------------------------------------------
TMMaskTest:
        ASL.W     #1,D1                         ; table of words
        LEA       TJump(PC),A5
        MOVE.W    0(A5,D1.W),D1
        LEA       0(A5,D1.W),A5
        JMP       (A5)
TMMaskError:
        BTST      #tmLoop,D7
        BEQ.S     TMMaskTest.checkStop
TMMaskTest.forever:
        LEA       TMMaskTest.forever(PC),A6     ; do the defective test again and again
        JMP       (A5)
TMMaskTest.checkStop:
        BTST      #tmStop,D7
        BNE.W     TMTestsDone
TMMaskNext:
        ; Next cycle. The bit of test 7 gives 256 more cycles. Test 7 itself has no function. Its
        ; bit stays 1 until the counter is 0 for the first time.
        SUBQ.B    #1,D7
        BNE.W     TMMaskCycle
        BCLR      #15,D7                        ; bit of test 7
        BNE.W     TMMaskCycle
        BRA.W     TMTestsDone

;---------------------------------------------------------------------------------------------------
; TMLeave                                                                                   $001F2C
;
; End of `TestManager`: puts SR and all registers back. `TMIntsOff` keeps the interrupts off.
; `TMSerial` goes to the serial Test Manager and does not return.
;
; In:    the saved SR and registers on the stack
; Out:   none
; Uses:  all. They come from the stack, where `TestManager` saved them
; Name:  ours. Apple: TestMgrExit, USTTestMgr.a:453
;---------------------------------------------------------------------------------------------------
TMLeave:
        MOVE.W    (SP)+,SR
TMLeave.registers:
        MOVEM.L   (SP)+,D0-A6
        RTS
TMIntsOff:
        MOVE.W    (SP)+,D0                      ; ignore the saved SR: it stays $2700
        BRA.S     TMLeave.registers
TMSerial:
        MOVEQ     #0,D6                         ; no error, no flags
        MOVEQ     #0,D7

;---------------------------------------------------------------------------------------------------
; TMRestart                                                                                 $001F3C
;
; The serial Test Manager, the last step after the Sad Mac. It gets commands from a test computer at
; the modem port, with 9600 baud. Each command starts with `*` and a letter or digit:
;
;  *S  stop the message             *L aaaaaaaa  set the load address
;  *B nnnn  set the byte count      *D data  load the bytes, with a checksum
;  *C ssssssss  check the checksum  *G aaaaaaaa  call a program
;  *0 aaaaaaaa, *1 aaaaaaaa  set A0 or A1, the limits for a RAM test
;  *2, *3  no function              *4  clear the result codes
;  *5  send the message each second *A, *H  numbers as hexadecimal digits, or as bytes
;  *R  send the result codes        *M  send the memory at the load address
;  *E  send the arguments back      *I  start the power-on tests again
;  *T ttttcccc ffff  do test t for c cycles, with the flags f
;
; After a command, the Test Manager sends `*`, the command, CR and LF. It sends back each letter
; that is not a command. The message is, for example, *APPLE*876543210000*2* for "no error": minor
; code, major code, and 2 for the SE. The Classic also sends 2.
;
; The code uses no RAM. All data is in registers, and each subroutine returns through A6. D7 has the
; flags and the major code, and D6 the minor code. A4 has the load address, and D3 the checksum. D4
; has the timer count and the byte count.
;
; In:    D7    flags and major code
;        D6    minor code
; Out:   does not return
; Uses:  all registers, USP
; Apple: OS/StartMgr/USTTestMgr.a:1083-1935. That version uses a table of commands
; Map:   TMRESTART and TMENTRY1
;---------------------------------------------------------------------------------------------------
TMRestart:
TMENTRY1:
        MOVE.W    #$2700,SR
        MOVEQ     #0,D5
        LEA       TMRestart.main(PC),A6
        JMP       TMInitSCC(PC)                 ; initialize the SCC
        ; The loop of the Test Manager: read a letter, do its command, and send the message if
        ; necessary.
TMRestart.main:
        LEA       TMRestart.input(PC),A6
        JMP       TMGetChar(PC)
TMRestart.input:
        TST.W     D5
        BMI.W     TMRestart.message             ; no input
        ANDI.B    #$7F,D5                       ; 7 bits
        CMPI.B    #'*',D5
        BNE.S     TMRestart.notStar
        BSET      #tmStar,D7                    ; the next letter is a command
        BRA.W     TMRestart.message
TMRestart.notStar:
        BTST      #tmStar,D7
        BEQ.W     TMRestart.invalid             ; not a command: send it back
        BCLR      #tmStar,D7
        ; S: stop the message.
        CMPI.B    #'S',D5
        BNE.S     TMRestart.tryL
        BCLR      #tmMsgQ,D7
        BCLR      #tmTimer,D7
        BRA.W     TMRestart.reply
        ; L: load address. If echo is on, the commands L, B, 0, 1 and T send their arguments back.
TMRestart.tryL:
        CMPI.B    #'L',D5
        BNE.S     TMRestart.tryB
        MOVEQ     #4,D2
        LEA       TMRestart.gotL(PC),A6
        JMP       TMGetNBytes(PC)
TMRestart.gotL:
        MOVEA.L   D1,A4                         ; A4 = load address
        BTST      #tmEcho,D7
        BEQ.W     TMRestart.reply
        BCLR      #tmCrLf,D7
        MOVE.L    D1,D0
        MOVEQ     #4,D2
        LEA       TMRestart.reply(PC),A6
        JMP       TMPutNBytes(PC)
        ; B: byte count for D and M.
TMRestart.tryB:
        CMPI.B    #'B',D5
        BNE.S     TMRestart.tryD
        MOVEQ     #2,D2
        LEA       TMRestart.gotB(PC),A6
        JMP       TMGetNBytes(PC)
TMRestart.gotB:
        MOVE.W    D1,D4
        BTST      #tmEcho,D7
        BEQ.W     TMRestart.reply
        BCLR      #tmCrLf,D7
        MOVE.L    D1,D0
        MOVEQ     #2,D2
        LEA       TMRestart.reply(PC),A6
        JMP       TMPutNBytes(PC)
        ; D: read data to the load address. D3 = sum of the bytes.
TMRestart.tryD:
        CMPI.B    #'D',D5
        BNE.S     TMRestart.tryC
        MOVEQ     #0,D3
        SUBQ.W    #1,D4
        BGE.S     TMRestart.data
        CLR.W     D4                            ; a count of 0 reads 1 byte
TMRestart.data:
        MOVE.W    #1,D2
        LEA       TMRestart.gotByte(PC),A6
        JMP       TMGetNBytes(PC)
TMRestart.gotByte:
        MOVE.B    D1,(A4)+
        MOVEQ     #0,D0
        MOVE.B    D1,D0
        ADD.L     D0,D3
        DBF       D4,TMRestart.data
        BRA.W     TMRestart.reply
        ; C: compare the checksum. The reply is G for good, or N for not good, not C. There is a
        ; fault here: TMPutNBytes, which sends the reply to D, writes 1 into D3. Thus the code
        ; compares the argument with 1, and a good checksum gives N.
TMRestart.tryC:
        CMPI.B    #'C',D5
        BNE.S     TMRestart.tryG
        MOVEQ     #4,D2
        LEA       TMRestart.gotC(PC),A6
        JMP       TMGetNBytes(PC)
TMRestart.gotC:
        SWAP      D5
        MOVE.B    #'G',D5
        SWAP      D5
        CMP.L     D1,D3                         ; the same
        BEQ.W     TMRestart.reply
        SWAP      D5
        MOVE.B    #'N',D5
        SWAP      D5
        BRA.W     TMRestart.reply
        ; G: call a program. First send the reply. The program returns through A6.
TMRestart.tryG:
        CMPI.B    #'G',D5
        BNE.S     TMRestart.try0
        MOVEQ     #4,D2
        LEA       TMRestart.gotG(PC),A6
        JMP       TMGetNBytes(PC)
TMRestart.gotG:
        MOVEA.L   D1,A3                         ; A3 = the program
        MOVE.B    #'*',D0
        LEA       TMRestart.sendG(PC),A6
        JMP       TMOutChar(PC)
TMRestart.sendG:
        MOVE.B    #'G',D0
        LEA       TMRestart.sendEnd(PC),A6
        JMP       TMOutChar(PC)
TMRestart.sendEnd:
        BSET      #tmCrLf,D7
        MOVEQ     #0,D2                         ; only CR and LF
        LEA       TMRestart.callIt(PC),A6
        JMP       TMPutNBytes(PC)
TMRestart.callIt:
        BCLR      #tmCrLf,D7
        LEA       TMRestart.reply(PC),A6
        JMP       (A3)                          ; D0-D7 and A0-A4 have the values of the Test Manager
        ; 0 and 1: set A0 and A1.
TMRestart.try0:
        CMPI.B    #'0',D5
        BNE.S     TMRestart.try1
        MOVEQ     #4,D2
        LEA       TMRestart.got0(PC),A6
        JMP       TMGetNBytes(PC)
TMRestart.got0:
        MOVEA.L   D1,A0
        BTST      #tmEcho,D7
        BEQ.W     TMRestart.reply
        BCLR      #tmCrLf,D7
        MOVE.L    D1,D0
        MOVEQ     #4,D2
        LEA       TMRestart.reply(PC),A6
        JMP       TMPutNBytes(PC)
TMRestart.try1:
        CMPI.B    #'1',D5
        BNE.S     TMRestart.try2
        MOVEQ     #4,D2
        LEA       TMRestart.got1(PC),A6
        JMP       TMGetNBytes(PC)
TMRestart.got1:
        MOVEA.L   D1,A1
        BTST      #tmEcho,D7
        BEQ.W     TMRestart.reply
        BCLR      #tmCrLf,D7
        MOVE.L    D1,D0
        MOVEQ     #4,D2
        LEA       TMRestart.reply(PC),A6
        JMP       TMPutNBytes(PC)
        ; 2 and 3 have no function here. In Apple's source of 1994 they are for the cache and the
        ; MMU.
TMRestart.try2:
        CMPI.B    #'2',D5
        BNE.S     TMRestart.try3
        BRA.W     TMRestart.reply
TMRestart.try3:
        CMPI.B    #'3',D5
        BNE.S     TMRestart.try4
        BRA.W     TMRestart.reply
TMRestart.try4:
        CMPI.B    #'4',D5
        BNE.S     TMRestart.try5
        CLR.W     D7                            ; no major code
        MOVEQ     #0,D6                         ; no minor code
        BRA.W     TMRestart.reply
TMRestart.try5:
        CMPI.B    #'5',D5
        BNE.S     TMRestart.tryA
        BSET      #tmTimer,D7
        BSET      #tmMsgQ,D7
        MOVE.W    #tmSecond,D4
        SWAP      D4                            ; the timer count is in the high word
        LEA       TMRestart.reply(PC),A6
        JMP       TMStartTimer(PC)              ; start the timer
TMRestart.tryA:
        CMPI.B    #'A',D5
        BNE.S     TMRestart.tryH
        BSET      #tmAscii,D7
        BRA.W     TMRestart.reply
TMRestart.tryH:
        CMPI.B    #'H',D5
        BNE.S     TMRestart.tryR
        BCLR      #tmAscii,D7
        BRA.W     TMRestart.reply
        ; R: send the minor code, then the major code.
TMRestart.tryR:
        CMPI.B    #'R',D5
        BNE.S     TMRestart.tryM
        BCLR      #tmCrLf,D7
        MOVE.L    D6,D0
        MOVEQ     #4,D2
        LEA       TMRestart.sendMajor(PC),A6
        JMP       TMPutNBytes(PC)
TMRestart.sendMajor:
        BCLR      #tmCrLf,D7
        MOVE.W    D7,D0
        MOVEQ     #2,D2
        LEA       TMRestart.reply(PC),A6
        JMP       TMPutNBytes(PC)
        ; M: send the memory, each long word with CR and LF.
TMRestart.tryM:
        CMPI.B    #'M',D5
        BNE.S     TMRestart.tryE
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
        JMP       TMPutNBytes(PC)
TMRestart.dumpNext:
        DBF       D4,TMRestart.dumpLong
        BRA.W     TMRestart.reply
TMRestart.tryE:
        CMPI.B    #'E',D5
        BNE.S     TMRestart.tryI
        BSET      #tmEcho,D7
        BRA.W     TMRestart.reply
TMRestart.tryI:
        CMPI.B    #'I',D5
        BNE.S     TMRestart.tryT
        JMP       StartTest1(PC)
        ; T: do a test. The arguments are the test number, the number of cycles, and the flags. The
        ; user stack pointer keeps the first 2 values, because no other register is free.
TMRestart.tryT:
        CMPI.B    #'T',D5
        BNE.W     TMRestart.invalid
        MOVEQ     #4,D2
        LEA       TMRestart.gotTest(PC),A6
        JMP       TMGetNBytes(PC)
TMRestart.gotTest:
        MOVEA.L   D1,A2
        MOVE.L    A2,USP
        MOVEQ     #2,D2
        LEA       TMRestart.gotFlags(PC),A6
        JMP       TMGetNBytes(PC)
TMRestart.gotFlags:
        MOVE.W    D1,D4
        MOVE.W    #$1C,D2                       ; low 4 bits to the flags tmStop, tmLoop, tmPram, tmBoot
        LSL.L     D2,D1
        OR.L      D1,D7
        BTST      #tmEcho,D7
        BEQ.S     TMRestart.cycle
        MOVE.L    USP,A2
        MOVE.L    A2,D0
        MOVEQ     #4,D2
        LEA       TMRestart.echoFlags(PC),A6
        JMP       TMPutNBytes(PC)
TMRestart.echoFlags:
        MOVE.W    D4,D0
        MOVEQ     #2,D2
        LEA       TMRestart.cycle(PC),A6
        JMP       TMPutNBytes(PC)
TMRestart.cycle:
        MOVEQ     #0,D6                         ; no error
        MOVE.L    USP,A2
        MOVE.L    A2,D1
        SWAP      D1                            ; test number
        MOVE.B    #'?',D5                       ; reply if there is no such test
        CMP.W     NumCritTests(PC),D1
        BGE.S     TMRestart.invalid
        ASL.W     #1,D1
        LEA       TJump(PC),A5
        MOVE.W    0(A5,D1.W),D1
        LEA       0(A5,D1.W),A5                 ; A5 = the test
        LEA       TMRestart.testDone(PC),A6
        JMP       (A5)
TMRestart.testDone:
        TST.L     D6
        BEQ.S     TMRestart.countCycle
        BTST      #tmLoop,D7
        BEQ.S     TMRestart.checkStop
TMRestart.forever:
        LEA       TMRestart.forever(PC),A6      ; do the defective test again and again
        JMP       (A5)
TMRestart.checkStop:
        BTST      #tmStop,D7
        BNE.S     TMRestart.testEnd
TMRestart.countCycle:
        MOVE.L    USP,A2                        ; the low word is the number of cycles
        MOVE.L    A2,D1
        SUBQ.W    #1,D1
        MOVEA.L   D1,A2
        MOVE.L    A2,USP
        TST.W     D1
        BEQ.S     TMRestart.testEnd             ; the last cycle is complete
        LEA       TMRestart.afterCycle(PC),A6
        JMP       TMGetChar(PC)
TMRestart.afterCycle:
        TST.W     D5                            ; input from the port stops the test
        BMI.S     TMRestart.cycle
TMRestart.testEnd:
        MOVE.L    #$540054,D5                   ; T in the 2 words, for the reply
        BRA.S     TMRestart.reply
        ; Not a command: send the letter back.
TMRestart.invalid:
        CLR.W     D0
        MOVE.B    D5,D0
        LEA       TMRestart.replyDone(PC),A6
        JMP       TMOutChar(PC)
        ; Send the reply: `*`, the command from the high word of D5, CR, LF.
TMRestart.reply:
        MOVE.B    #'*',D0
        LEA       TMRestart.sendCmd(PC),A6
        JMP       TMOutChar(PC)
TMRestart.sendCmd:
        SWAP      D5
        MOVE.B    D5,D0
        SWAP      D5
        LEA       TMRestart.sendCrLf(PC),A6
        JMP       TMOutChar(PC)
TMRestart.sendCrLf:
        BSET      #tmCrLf,D7
        MOVEQ     #0,D2
        LEA       TMRestart.replyDone(PC),A6
        JMP       TMPutNBytes(PC)
TMRestart.replyDone:
        BCLR      #tmCrLf,D7
        ; Is there a message to send? With the timer, send it again each second. Without the timer,
        ; send it one time.
TMRestart.message:
        BTST      #tmMsgQ,D7
        BEQ.S     TMRestart.mainEnd
        BTST      #tmTimer,D7
        BEQ.S     TMRestart.send
        MOVE.W    #tmSecond,D0
        LEA       TMRestart.timerDone(PC),A6
        JMP       TMCheckTimer(PC)
TMRestart.timerDone:
        TST.W     D0
        BPL.S     TMRestart.mainEnd             ; the second is not complete
        ; Send the message. The first byte of each text is its length - 1.
TMRestart.send:
        LEA       TMRestart.headText(PC),A1
        CLR.W     D4
        MOVE.B    (A1)+,D4
TMRestart.headLoop:
        MOVE.B    (A1)+,D0
        LEA       TMRestart.headNext(PC),A6
        JMP       TMOutChar(PC)
TMRestart.headNext:
        DBF       D4,TMRestart.headLoop
        BCLR      #tmCrLf,D7
        BSET      #tmAscii,D7                   ; always as digits
        MOVE.L    D6,D0                         ; minor code
        MOVEQ     #4,D2
        LEA       TMRestart.major(PC),A6
        JMP       TMPutNBytes(PC)
TMRestart.major:
        MOVE.W    D7,D0
        MOVEQ     #2,D2
        LEA       TMRestart.tail(PC),A6
        JMP       TMPutNBytes(PC)
TMRestart.tail:
        BCLR      #tmAscii,D7                   ; thus a message cancels the command A
        LEA       TMRestart.tailText(PC),A1
        CLR.W     D4
        MOVE.B    (A1)+,D4
TMRestart.tailLoop:
        MOVE.B    (A1)+,D0
        LEA       TMRestart.tailNext(PC),A6
        JMP       TMOutChar(PC)
TMRestart.tailNext:
        DBF       D4,TMRestart.tailLoop
        BTST      #tmTimer,D7
        BNE.S     TMRestart.mainEnd
        BCLR      #tmMsgQ,D7                    ; only one time
TMRestart.mainEnd:
        BRA.W     TMRestart.main
TMRestart.headText:
        DC.B      $06,'*APPLE*'
TMRestart.tailText:
        DC.B      $04,'*2*',$0D,$0A             ; 2 = Macintosh SE. The Classic did not change it

;---------------------------------------------------------------------------------------------------
; TMGetChar                                                                                 $0022EC
;
; Reads a byte from the modem port, if there is one.
;
; In:    D7    flags
;        A6    return address
; Out:   D5.W  $8000 = no input. If not, the high byte has the error bits of the SCC, and the low
;        byte is the input
;        D5    after a `*`, the input is also in the high word, as the command
; Uses:  D0, D5, A2
; Name:  ours. Apple: GetChar, USTTestMgr.a:2428
;---------------------------------------------------------------------------------------------------
TMGetChar:
        MOVE.W    #-$8000,D5                    ; no input
        BTST      #tmSccOK,D7
        BEQ.S     TMGetChar.noInput
        LEA       SCCRBase,A2
        BTST      #0,aCtl(A2)                   ; register 0, bit 0: there is input
        BEQ.S     TMGetChar.noInput
        MOVE.B    #1,D0                         ; select register 1
        LEA       SCCWBase,A2
        MOVE.B    D0,aCtl(A2)
        LEA       SCCRBase,A2
        MOVE.B    aCtl(A2),D0
        ANDI.B    #$70,D0                       ; parity, overrun and framing errors
        BEQ.S     TMGetChar.read
        LEA       SCCWBase,A2
        MOVE.B    #$30,aCtl(A2)                 ; command: reset the errors
TMGetChar.read:
        BCLR      #$F,D5                        ; get the byte
        LSL.L     #8,D0
        OR.W      D0,D5
        LEA       SCCRBase,A2
        MOVE.B    aData(A2),D5
        BTST      #tmStar,D7
        BEQ.S     TMGetChar.exit
        MOVE.B    D5,D0
        SWAP      D5                            ; keep the command in the high word
        MOVE.B    D0,D5
        SWAP      D5
TMGetChar.exit:
        JMP       (A6)
        ; This is a part of code that is not in this ROM: bit 18 selects only 2 NOPs.
TMGetChar.noInput:
        BTST      #tmNoSleep,D7
        BEQ.S     TMGetChar.exit2
        NOP
        NOP
TMGetChar.exit2:
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; TMCvtAscii                                                                                $00235C
;
; Changes an ASCII digit to its value. An incorrect digit gives 0, but the codes between `9` and `A`
; are also accepted.
;
; In:    D0.B  digit, `0`-`9` or `A`-`F`
;        A6    return address
; Out:   D0.W  0-15
; Uses:  D0
; Name:  ours. Apple: CvtAscii, USTTestMgr.a:2466
;---------------------------------------------------------------------------------------------------
TMCvtAscii:
        ANDI.W    #$7F,D0
        SUBI.B    #'0',D0
        BMI.S     TMCvtAscii.error              ; below `0`
        CMPI.B    #$16,D0
        BGT.S     TMCvtAscii.error              ; above `F`
        CMPI.B    #9,D0
        BLE.S     TMCvtAscii.exit
        SUBQ.B    #7,D0                         ; `A`-`F`
TMCvtAscii.exit:
        JMP       (A6)
TMCvtAscii.error:
        CLR.W     D0
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; TMGetNBytes                                                                               $00237A
;
; Reads a number from the modem port. The routine waits until all bytes are there.
;
; In:    D2.W  number of bytes, 1-4
;        D7    flag `tmAscii`: 2 digits for each byte
;        A6    return address
; Out:   D1.L  the number
; Uses:  D0-D2, D5, A2, A5, A6
; Name:  ours. Apple: GetNBytes, USTTestMgr.a:2494
;---------------------------------------------------------------------------------------------------
TMGetNBytes:
        MOVEA.L   A6,A5                         ; TMGetChar returns through A6
        MOVEQ     #0,D1
        BTST      #tmAscii,D7
        BEQ.S     TMGetNBytes.count
        ASL.W     #1,D2                         ; 2 digits for each byte
TMGetNBytes.count:
        SUBQ.W    #1,D2
TMGetNBytes.wait:
        LEA       TMGetNBytes.input(PC),A6
        JMP       TMGetChar(PC)
TMGetNBytes.input:
        TST.W     D5
        BMI.S     TMGetNBytes.wait              ; no input: wait
        MOVE.B    D5,D0
        BTST      #tmAscii,D7
        BEQ.S     TMGetNBytes.byte
        LEA       TMGetNBytes.digit(PC),A6
        JMP       TMCvtAscii(PC)
TMGetNBytes.digit:
        LSL.L     #4,D1
        OR.B      D0,D1
        BRA.S     TMGetNBytes.next
TMGetNBytes.byte:
        LSL.L     #8,D1
        MOVE.B    D0,D1
TMGetNBytes.next:
        DBF       D2,TMGetNBytes.wait
        JMP       (A5)

;---------------------------------------------------------------------------------------------------
; TMPutNBytes                                                                               $0023B4
;
; Sends a number to the modem port, high byte first, then CR and LF if the flag `tmCrLf` is set.
;
; In:    D0    the number
;        D2.W  number of bytes: 0, 2 or 4. 0 = only CR and LF. 1 and 3 do not work, see below
;        D7    flags `tmAscii` and `tmCrLf`
;        A6    return address
; Out:   none
; Uses:  D0-D3, A2, A5, A6
; Name:  ours. Apple: PutNBytes, USTTestMgr.a:2562
;---------------------------------------------------------------------------------------------------
TMPutNBytes:
        MOVEA.L   A6,A5
        MOVE.L    D0,D3
        TST.W     D2
        BEQ.S     TMPutNBytes.end               ; only CR and LF
        ; Rotate the first byte of the number to the top of D3. The correct count is (4 - D2) * 8,
        ; but the NEG makes it (D2 - 4) * 8. ROL uses only the low 6 bits, and a rotation of 32
        ; bits has no effect. Thus 4 and 2 bytes are correct (-16 is 48, the same as 16). For 1 or 3
        ; bytes the routine sends incorrect bytes. All callers send 0, 2 or 4 bytes. The 1994
        ; source has no NEG (USTTestMgr.a:2569-2572).
        MOVE.W    D2,D1
        MOVEQ     #4,D0
        SUB.W     D1,D0
        NEG.W     D0
        MULU.W    #8,D0
        ROL.L     D0,D3
        MOVEQ     #0,D0
        BTST      #tmAscii,D7
        BEQ.S     TMPutNBytes.count
        ASL.W     #1,D2                         ; 2 digits for each byte
TMPutNBytes.count:
        SUBQ.W    #1,D2
TMPutNBytes.loop:
        BTST      #tmAscii,D7
        BNE.S     TMPutNBytes.digit
        ROL.L     #8,D3                         ; next byte
        MOVE.B    D3,D0
        BRA.S     TMPutNBytes.send
TMPutNBytes.digit:
        ROL.L     #4,D3                         ; next 4 bits
        MOVE.B    D3,D0
        ANDI.B    #$F,D0
        CMPI.B    #$A,D0
        BLT.S     TMPutNBytes.toAscii
        ADDQ.B    #7,D0                         ; `A`-`F`
TMPutNBytes.toAscii:
        ADDI.B    #'0',D0
TMPutNBytes.send:
        LEA       TMPutNBytes.next(PC),A6
        JMP       TMOutChar(PC)
TMPutNBytes.next:
        DBF       D2,TMPutNBytes.loop
TMPutNBytes.end:
        BTST      #tmCrLf,D7
        BEQ.S     TMPutNBytes.exit
        MOVE.B    #$D,D0                        ; CR
        LEA       TMPutNBytes.lf(PC),A6
        JMP       TMOutChar(PC)
TMPutNBytes.lf:
        MOVE.B    #$A,D0                        ; LF
        LEA       TMPutNBytes.exit(PC),A6
        JMP       TMOutChar(PC)
TMPutNBytes.exit:
        JMP       (A5)

;---------------------------------------------------------------------------------------------------
; TMOutChar                                                                                 $002422
;
; Sends a byte to the modem port and waits until the SCC completes it.
;
; In:    D0.B  the byte
;        A6    return address
; Out:   none
; Uses:  D0, A2
; Name:  ours. Apple: OutChar, USTTestMgr.a:2249
;---------------------------------------------------------------------------------------------------
TMOutChar:
        LEA       SCCWBase,A2
        MOVE.B    #$30,aCtl(A2)                 ; reset the errors
        MOVE.B    D0,aData(A2)
TMOutChar.wait:
        LEA       SCCWBase,A2
        MOVE.W    #1,D0
        MOVE.B    D0,aCtl(A2)                   ; select register 1
        LEA       SCCRBase,A2
        BTST      #0,aCtl(A2)                   ; bit 0: all sent
        BEQ.S     TMOutChar.wait
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; TMInitSCC                                                                                 $002450
;
; Initializes channel A of the SCC, the modem port: 8 bits, no parity, 2 stop bits, 9600 baud, no
; interrupts.
;
; In:    A6    return address
; Out:   D7    flag `tmSccOK`
; Uses:  D0, D7, A0, A1
; Name:  ours. Apple: InitSCC, USTTestMgr.a:2172
; Doc:   SCC User's Manual (Zilog, 1992), pages 5-2 to 5-20, for each value of the table
;---------------------------------------------------------------------------------------------------
TMInitSCC:
        LEA       SCCWBase,A0
        TST.B     (A0)
        LEA       TMInitSCC.table(PC),A1
TMInitSCC.register:
        MOVE.B    (A1)+,D0                      ; register number, $FF = end
        BMI.S     TMInitSCC.done
        MOVE.B    D0,aCtl(A0)
        MOVE.B    (A1)+,aCtl(A0)                ; its value
        BRA.S     TMInitSCC.register
TMInitSCC.done:
        BSET      #tmSccOK,D7
        LEA       SCCRBase,A0
        MOVE.B    aData(A0),D0                  ; remove an old byte
        LEA       VBase,A1
        MOVE.B    #$18,vDIRA(A1)                ; outputs: PA3 and PA4
        MOVE.B    vBufA(A1),D0
        BSET      #vSync,D0                     ; as in StartTest1
        MOVE.B    D0,vBufA(A1)
        JMP       (A6)
TMInitSCC.table:
        DC.B      9,$C0                         ; reset the SCC
        DC.B      15,0                          ; no interrupts from the external lines
        DC.B      4,$4C                         ; clock / 16, 2 stop bits, no parity
        DC.B      11,$50                        ; clock from the baud rate generator
        DC.B      14,0                          ; stop the generator
        DC.B      12,10                         ; its count, low byte: 10 = 9600 baud (9559 from 3.670702 MHz)
        DC.B      13,0                          ; high byte
        DC.B      14,1                          ; start the generator
        ; Register 10 = 0: NRZ. Register 3 = $C1: receive 8 bits. Register 5 = $EA: send 8 bits, DTR
        ; and RTS on. Register 1 = 0: no interrupts. Then the end.
        DC.B      $0A,$00,$03,$C1,$05,$EA,$01,$00,$FF,$FF

;---------------------------------------------------------------------------------------------------
; TMStartTimer                                                                              $0024AC
;
; Starts timer 2 of the VIA with its largest count, without interrupts. One period is 65535 pulses
; of the VIA clock, almost 84 ms.
;
; In:    A6    return address
; Out:   none
; Uses:  A2
; Name:  ours. Apple: StartTimer, USTTestMgr.a:2365
;---------------------------------------------------------------------------------------------------
TMStartTimer:
        LEA       VBase,A2
        CLR.B     vACR(A2)                      ; count the VIA clock
        MOVE.B    #$20,vIER(A2)                 ; timer 2 interrupt off
        MOVE.B    #$FF,vT2C(A2)
        MOVE.B    #$FF,vT2CH(A2)                ; this starts the timer
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; TMCheckTimer                                                                              $0024CA
;
; Tests if a number of timer periods is complete. At the end of each period the routine starts the
; timer again.
;
; In:    D0.W  number of periods for the next time, less 1
;        D4    the counter, in the high word
;        A6    return address
; Out:   D0.W  bit 15 = 1: the time is complete
; Uses:  D0, D4, A2
; Name:  ours. Apple: CheckTimer, USTTestMgr.a:2396
;---------------------------------------------------------------------------------------------------
TMCheckTimer:
        BCLR      #$F,D0                        ; not complete
        LEA       VBase,A2
        BTST      #5,vIFR(A2)                   ; bit 5: timer 2 is at 0
        BEQ.S     TMCheckTimer.exit
        MOVE.B    #$20,vIER(A2)
        MOVE.B    #$FF,vT2C(A2)
        MOVE.B    #$FF,vT2CH(A2)                ; start it again
        SWAP      D4                            ; count one period
        SUBQ.W    #1,D4
        BPL.S     TMCheckTimer.store            ; more periods
        MOVE.W    D0,D4                         ; start the count again
        BSET      #15,D0                        ; complete
TMCheckTimer.store:
        SWAP      D4
TMCheckTimer.exit:
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; TMStoreResults                                                                            $0024FE
;
; Writes D7 and D6, and a checksum, to the parameter RAM of the clock chip. This part removes the
; write protection. The code after it writes the bytes.
;
; In:    D7    flags and major code
;        D6    minor code
;        A6    return address
; Out:   none
; Uses:  D0-D5, A0, A4-A6
; Name:  ours. Apple: StoreResults, USTTestMgr.a:873
;---------------------------------------------------------------------------------------------------
TMStoreResults:
        MOVEA.L   A6,A4                         ; return address of this routine
        LEA       StoreResultBytes(PC),A6
        JMP       ClkWpOff(PC)

;---------------------------------------------------------------------------------------------------
; StoreResultBytes                                                                          $002508
;
; Writes the result of a test of the hardware into the last 16 bytes of the parameter RAM. This is
; the second part of StoreResults at $0024FE, which removes the write protection of the clock chip
; first. The bytes stay there when the power is off. In Apple's source they are for the test
; department (USTTestMgr.a:858-866). In a Classic, the driver .EDisk writes the name of a start-up
; application into the same 16 bytes (EDiskSaveStart).
;
;   Byte 240-243: D7, the number of the test and its flags
;   Byte 244-247: D6, the bad bits
;   Byte 248-249: 'DH', the mark for results from the SE and the Classic.
;                  The Mac II and the IIx write 'TH'
;   Byte 250-251: the sum of bytes 240 to 247
;   Byte 252-255: for tests that operate in RAM
;
; In:    D7.L  the first 4 bytes
;        D6.L  the next 4 bytes
;        A4    the return address. The code uses no stack
; Out:   D6 and D7 do not change. Each makes one full turn
; Uses:  D0-D5, A0, A5, A6
; Name:  ours
; Apple: OS/StartMgr/USTTestMgr.a:857-940, the part after ClkWpOff
;---------------------------------------------------------------------------------------------------
StoreResultBytes:
        MOVEQ     #0,D4                         ; D4 = the sum of the bytes
        MOVEQ     #0,D3                         ; D3 = the number of the byte, from 0
        ; Send the 4 bytes of D7, the high byte first.
StoreResultBytes.sendD7:
        ROL.L     #8,D7
        MOVE.B    D7,D2                         ; the byte to write
        MOVE.B    D3,D1                         ; its address
        LEA       StoreResultBytes.sentD7(PC),A6
        JMP       WrXByte(PC)                   ; also adds the byte to D4
StoreResultBytes.sentD7:
        ADDQ.W    #1,D3
        CMPI.W    #4,D3                         ; 4 bytes done?
        BLT.S     StoreResultBytes.sendD7
        ; Send the 4 bytes of D6.
StoreResultBytes.sendD6:
        ROL.L     #8,D6
        MOVE.B    D6,D2
        MOVE.B    D3,D1
        LEA       StoreResultBytes.sentD6(PC),A6
        JMP       WrXByte(PC)
StoreResultBytes.sentD6:
        ADDQ.W    #1,D3
        CMPI.W    #8,D3
        BLT.S     StoreResultBytes.sendD6
        ; Send the mark and the sum. WrXByte continues to add to D4, but the copy in D5 does not
        ; change.
        MOVE.L    #'DH'<<16,D5                  ; the mark of the SE and the Classic. The Mac II and the source of 1994 have 'TH'
        MOVE.W    D4,D5                         ; the sum of the first 8 bytes
StoreResultBytes.sendD5:
        ROL.L     #8,D5
        MOVE.B    D5,D2
        MOVE.B    D3,D1
        LEA       StoreResultBytes.sentD5(PC),A6
        JMP       WrXByte(PC)
StoreResultBytes.sentD5:
        ADDQ.W    #1,D3
        CMPI.W    #$C,D3
        BLT.S     StoreResultBytes.sendD5
        JMP       (A4)                          ; back to the caller of StoreResults

;---------------------------------------------------------------------------------------------------
; ClkSendByte                                                                               $002558
;
; Sends one byte to the clock chip, the high bit first. The chip has a serial line on 3 bits of VIA
; buffer B: data, clock and enable. The caller must pull the enable line low first.
;
; In:    D1.B  the byte
;        A6    the return address. The code uses no stack
; Out:   none
; Uses:  D0, D1, A0
; Name:  ours
; Apple: OS/IoPrimitives/ClockPRAMPrimitives.a:583-595, SendToClk, does the same with the same
;        method
;---------------------------------------------------------------------------------------------------
ClkSendByte:
        LEA       VBase,A0                      ; VIA buffer B
        MOVEQ     #7,D0                         ; 8 bits
        ; D0 has 2 uses. The low word is the counter, and SWAP hides it while the other word holds
        ; the port byte.
ClkSendByte.nextBit:
        SWAP      D0
        MOVE.B    (A0),D0                       ; the value of the port
        ; Put the top bit of D1 in bit 0, the data line. The first rotation moves the old data bit
        ; to the top, and the last one pushes it out.
        ROR.B     #1,D0                         ; the old data bit goes to bit 7
        ROXL.B    #1,D1                         ; X = the next bit to send
        ROXL.B    #1,D0                         ; X goes into the data bit
        BCLR      #vRTCClk,D0                   ; clock low, with the new data
        MOVE.B    D0,(A0)
        BSET      #vRTCClk,D0                   ; clock high: the chip reads the bit
        MOVE.B    D0,(A0)
        SWAP      D0                            ; the counter again
        DBF       D0,ClkSendByte.nextBit
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; WrXByte                                                                                   $00257E
;
; Writes one byte into the last 16 bytes of the parameter RAM, without the use of RAM. It also adds
; the byte to the sum in D4. The parameter RAM has 256 bytes, and the clock chip must have an
; extended command of 2 bytes to get to all of them.
;
; In:    D1.B  the address. Only the low 4 bits count: 0 to 15 select bytes 240 to 255
;        D2.B  the byte to write
;        D4.W  the sum
;        A6    the return address. The code uses no stack
; Out:   D4.W  the sum plus the byte
; Uses:  D0-D2, D4, A0, A5, A6
; Name:  Apple, VectorTable.a:3834. The call is the same in USTTestMgr.a:909
;---------------------------------------------------------------------------------------------------
WrXByte:
        MOVEA.L   A6,A5                         ; A6 is necessary for the calls below
        LEA       VBase,A0
        BCLR      #vRTCEnb,(A0)                 ; enable the clock chip (active low)
        ANDI.W    #$FF,D2
        ADD.W     D2,D4                         ; the sum
        ; Make the extended command. Its bits are 0011 1aaa 0aaa aa00, where the a bits are the
        ; address. $BF40 sets the top 4 address bits, which gives 240 plus D1. Bit 7 of a command
        ; byte is 1 for a read, and the 2 ANDI instructions make it a write.
        ANDI.W    #$F,D1                        ; keep 0 to 15
        LSL.B     #2,D1                         ; into bits 2 to 5
        ADDI.W    #$BF40,D1
        ROR.W     #8,D1                         ; the first command byte, $BF
        ANDI.W    #$FF7F,D1                     ; $3F: an extended write
        LEA       WrXByte.second(PC),A6
        JMP       ClkSendByte(PC)
WrXByte.second:
        ROR.W     #8,D1
        ANDI.W    #$FF7F,D1                     ; no effect here: bit 7 is 0
        LEA       WrXByte.data(PC),A6
        JMP       ClkSendByte(PC)
WrXByte.data:
        MOVE.W    D2,D1                         ; the data byte
        LEA       WrXByte.done(PC),A6
        JMP       ClkSendByte(PC)
WrXByte.done:
        LEA       VBase,A0
        BSET      #vRTCEnb,(A0)                 ; end of the command
        JMP       (A5)
