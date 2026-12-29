; MEMTEST.s
; The power-on tests, the Test Manager, and the tests of the RAM and the ROM
; (OS/StartMgr/USTStartUp.a, USTTestMgr.a, STCritTests.a)
; $0019E8-$0029B4
;
; THE FIRST PART, from MEMTEST, is for StartTest1: a table of exception vectors and their handlers.
; They set a flag and an error code in D7. StartTest1 copies the table to address 0 after its tests,
; and then SysErrInit writes other vectors there.
;
; THE POWER-ON TESTS. StartTest1 is the first large step after a reset. It makes sure that the ROM,
; the start of the RAM and the address lines are good, and then goes to StartInit1. The larger part
; of the file is the Test Manager. A test computer or a program can test the RAM and the ROM with
; it. The tests of the ROM and the RAM are the last part of the file.
;
; THE ORDER. The code is the number of the error in D7.
;
;     test ROM at $F80000    if it is there, it gets control
;     VIA                    code 6, see below
;     jumper                 a connection from PA0 to PA1 of the VIA: a test computer has control
;     ROM checksum           code 1
;     SCSI chip, SWIM        no code
;     RAM, 4 reads           no test, see below
;     data bus               code $E
;     RAM below $400         code 2
;     size of the RAM        no error possible
;     address lines          code 5
;     RAM bank A, bank B     codes 3 and 4
;
; The last line is RamTest. StartInit1 calls it for the screen, before the beep, and at a cold start
; for the RAM below $40000. At a cold start, BootRetry calls it for the other RAM.
;
; This ROM has one more step than the first SE. ReadRAMBanks reads 1 long in each of the 4 MB,
; before the first test of the RAM. The jump to it replaces 12 bytes of the first ROM, and the
; routine is in SonyDriver2.s. The purpose of the reads is not known.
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
; Mac and then starts the serial Test Manager. With the jumper, there is no Sad Mac. If the jumper
; is there and all tests are good, the Macintosh does not start. It sends a message about
; each second.
;
; THE TEST MANAGER has 2 entries. They use the same tests, from the table TJump:
;
;     TMRestart     It gets commands from the modem port at 9600 baud. *R sends the 2 codes, *T does
;                   a test, and *G calls a program. It keeps no data in the RAM.
;     TestManager   The trap $A06B, for a program. It returns no result. With the flag tmPram it
;                   writes D7, D6, a mark and a sum to bytes 240-251 of the parameter RAM.
;
; THE LAST PART, from ClkWpOff, has the tests for StartTest1 and the Test Manager. Only ClkWpOff is
; for the clock chip. The Test Manager uses it to write its results. The routines of the traps for
; the clock and the parameter RAM are in SYSUTIL.s and CLOCK.s.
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
; WHERE TO START. Read StartTest1, then the command list at TMRestart.
;
; FAULTS. TstBusError, TestManager, TMRestart, TMPutNBytes, SizeMem and ExtRAMTest have faults.

MEMTEST:
        ; In Apple's source this is TMVectors (USTStartUp.a:447).
        ; The exception vectors for the power-on tests and the Test Manager, $000-$0FF. Vectors
        ; 13-14 and 48-58 are for a 68020, an FPU and a PMMU.
        ; The addresses are absolute: the ROM is at $400000. StartTest1 copies the table to address
        ; 0 only after its tests. Then SysErrInit writes other vectors. No other code uses the
        ; table.
        DC.L      $00002000                     ; 0: stack pointer
        DC.L      StartTest1                    ; 1: PC
        DC.L      TstBusError                   ; 2: bus error
        DC.L      TstAdrError                   ; 3: address error
        DC.L      TstIllError                   ; 4: illegal instruction
        DC.L      TstZerError                   ; 5: zero divide
        DC.L      TstChkError                   ; 6: CHK
        DC.L      TstTrapV                      ; 7: TRAPV
        DC.L      TstPrivError                  ; 8: privilege violation
        DC.L      TstTrace                      ; 9: trace
        DC.L      TstLineA                      ; 10: line 1010
        DC.L      TstLineF                      ; 11: line 1111
        DC.L      TstNotAssigned                ; 12
        DC.L      TstCpProtocol                 ; 13: coprocessor protocol error
        DC.L      TstFormat                     ; 14: incorrect frame format
        DC.L      TstSpurInt                    ; 15: interrupt without a vector
        DC.L      TstNotAssigned,TstNotAssigned,TstNotAssigned,TstNotAssigned ; 16-19
        DC.L      TstNotAssigned,TstNotAssigned,TstNotAssigned,TstNotAssigned ; 20-23
        DC.L      TstSpurInt                    ; 24: spurious interrupt
        DC.L      TstInt1,TstInt2,TstInt3,TstInt4 ; 25-28: interrupt levels 1-4
        DC.L      TstInt5,TstInt6,TstInt7       ; 29-31: interrupt levels 5-7
        DC.L      TstTrapN,TstTrapN,TstTrapN,TstTrapN ; 32-35: TRAP #0-3
        DC.L      TstTrapN,TstTrapN,TstTrapN,TstTrapN ; 36-39
        DC.L      TstTrapN,TstTrapN,TstTrapN,TstTrapN ; 40-43
        DC.L      TstTrapN,TstTrapN,TstTrapN,TstTrapN ; 44-47: TRAP #12-15
        DC.L      TstFpBranch                   ; 48: FPU, branch on an unordered condition
        DC.L      TstFpInexact                  ; 49: FPU, inexact result
        DC.L      TstFpZeroDiv                  ; 50: FPU, zero divide
        DC.L      TstFpUnderflow                ; 51: FPU, underflow
        DC.L      TstFpOperand                  ; 52: FPU, operand error
        DC.L      TstFpOverflow                 ; 53: FPU, overflow
        DC.L      TstFpNaN                      ; 54: FPU, signaling NaN
        DC.L      TstNotAssigned                ; 55
        DC.L      TstMmuConfig                  ; 56: PMMU, configuration
        DC.L      TstMmuIllegal                 ; 57: PMMU, illegal operation
        DC.L      TstMmuAccess                  ; 58: PMMU, access level
        DC.L      TstNotAssigned                ; 59
        DC.L      TstNotAssigned,TstNotAssigned,TstNotAssigned,TstNotAssigned ; 60-63

;---------------------------------------------------------------------------------------------------
; TstBusError                                                                               $001AE8
;
; Exception in a test: bus error. If the flag `tmBusErrOK` is set, the handler goes back to the test
; through A6, with the stack pointer from A5. No code in this ROM sets that flag.
;
; The tests read the flag `tmExcp`, which these handlers set. But `StartTest1` writes their
; addresses to the vectors only after its tests. Thus after power-on, no handler of this table can
; start in the first tests.
;
; In:    (SP)  the exception frame
;        D7    flags of the Test Manager
;        A5    stack pointer of the test
;        A6    return address of the test
; Out:   D7.W  $FF01, for an error that the test does not expect
; Uses:  D7, SP
; Name:  ours. Apple: BusError, USTStartUp.a:514
;---------------------------------------------------------------------------------------------------
TstBusError:
        BTST      #tmBusErrOK,D7
        BEQ.S     TstBusError.error
        MOVEA.L   A5,SP                         ; the stack as before the exception
        JMP       (A6)
TstBusError.error:
        MOVE.W    #$FF01,D7
        BRA.W     TstException

;---------------------------------------------------------------------------------------------------
; TstAdrError                                                                               $001AFA
;
; Exception in a test: address error.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF02
; Uses:  D7
; Name:  ours. Apple: AdrError, USTStartUp.a:522
;---------------------------------------------------------------------------------------------------
TstAdrError:
        MOVE.W    #$FF02,D7
        BRA.W     TstException

;---------------------------------------------------------------------------------------------------
; TstIllError                                                                               $001B02
;
; Exception in a test: illegal instruction.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF03
; Uses:  D7
; Name:  ours. Apple: illError, USTStartUp.a:525
;---------------------------------------------------------------------------------------------------
TstIllError:
        MOVE.W    #$FF03,D7
        BRA.W     TstException

;---------------------------------------------------------------------------------------------------
; TstZerError                                                                               $001B0A
;
; Exception in a test: zero divide.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF04
; Uses:  D7
; Name:  ours. Apple: ZerError, USTStartUp.a:528
;---------------------------------------------------------------------------------------------------
TstZerError:
        MOVE.W    #$FF04,D7
        BRA.W     TstException

;---------------------------------------------------------------------------------------------------
; TstChkError                                                                               $001B12
;
; Exception in a test: CHK instruction.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF05
; Uses:  D7
; Name:  ours. Apple: ChkError, USTStartUp.a:531
;---------------------------------------------------------------------------------------------------
TstChkError:
        MOVE.W    #$FF05,D7
        BRA.W     TstException

;---------------------------------------------------------------------------------------------------
; TstTrapV                                                                                  $001B1A
;
; Exception in a test: TRAPV instruction.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF06
; Uses:  D7
; Name:  ours. Apple: xTrapx, USTStartUp.a:534
;---------------------------------------------------------------------------------------------------
TstTrapV:
        MOVE.W    #$FF06,D7
        BRA.W     TstException

;---------------------------------------------------------------------------------------------------
; TstPrivError                                                                              $001B22
;
; Exception in a test: privilege violation.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF07
; Uses:  D7
; Name:  ours. Apple: PrivError, USTStartUp.a:537
;---------------------------------------------------------------------------------------------------
TstPrivError:
        MOVE.W    #$FF07,D7
        BRA.W     TstException

;---------------------------------------------------------------------------------------------------
; TstTrace                                                                                  $001B2A
;
; Exception in a test: trace.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF08
; Uses:  D7
; Name:  ours. Apple: Trace, USTStartUp.a:540
;---------------------------------------------------------------------------------------------------
TstTrace:
        MOVE.W    #$FF08,D7
        BRA.W     TstException

;---------------------------------------------------------------------------------------------------
; TstLineA                                                                                  $001B32
;
; Exception in a test: line 1010 instruction, thus a trap.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF09
; Uses:  D7
; Name:  ours. Apple: LineA, USTStartUp.a:543
;---------------------------------------------------------------------------------------------------
TstLineA:
        MOVE.W    #$FF09,D7
        BRA.W     TstException

;---------------------------------------------------------------------------------------------------
; TstLineF                                                                                  $001B3A
;
; Exception in a test: line 1111 instruction.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF0A
; Uses:  D7
; Name:  ours. Apple: LineF, USTStartUp.a:546
;---------------------------------------------------------------------------------------------------
TstLineF:
        MOVE.W    #$FF0A,D7
        BRA.W     TstException

;---------------------------------------------------------------------------------------------------
; TstNotAssigned                                                                            $001B42
;
; Exception in a test: vectors without a function: 12, 16-23, 55 and 59-63.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF0B
; Uses:  D7
; Name:  ours. Apple: NotAss, USTStartUp.a:549
;---------------------------------------------------------------------------------------------------
TstNotAssigned:
        MOVE.W    #$FF0B,D7
        BRA.W     TstException

;---------------------------------------------------------------------------------------------------
; TstCpProtocol                                                                             $001B4A
;
; Exception in a test: coprocessor protocol error. The 68000 does not have this exception.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF0C
; Uses:  D7
; Name:  ours. Apple: cpProtocol, USTStartUp.a:552
;---------------------------------------------------------------------------------------------------
TstCpProtocol:
        MOVE.W    #$FF0C,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstFormat                                                                                 $001B50
;
; Exception in a test: incorrect format of an exception frame. The 68000 does not have this
; exception.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF0D
; Uses:  D7
; Name:  ours. Apple: FormatX, USTStartUp.a:555
;---------------------------------------------------------------------------------------------------
TstFormat:
        MOVE.W    #$FF0D,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstSpurInt                                                                                $001B56
;
; Exception in a test: interrupt without a source or without a vector.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF0E
; Uses:  D7
; Name:  ours. Apple: SpurInterrupt, USTStartUp.a:558
;---------------------------------------------------------------------------------------------------
TstSpurInt:
        MOVE.W    #$FF0E,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstTrapN                                                                                  $001B5C
;
; Exception in a test: TRAP #0 to TRAP #15.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF0F
; Uses:  D7
; Name:  ours. Apple: Trap#N, USTStartUp.a:561
;---------------------------------------------------------------------------------------------------
TstTrapN:
        MOVE.W    #$FF0F,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstInt1                                                                                   $001B62
;
; Exception in a test: interrupt level 1.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF10
; Uses:  D7
; Name:  ours. Apple: IntLevel1, USTStartUp.a:564
;---------------------------------------------------------------------------------------------------
TstInt1:
        MOVE.W    #$FF10,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstInt2                                                                                   $001B68
;
; Exception in a test: interrupt level 2.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF11
; Uses:  D7
; Name:  ours. Apple: IntLevel2, USTStartUp.a:567
;---------------------------------------------------------------------------------------------------
TstInt2:
        MOVE.W    #$FF11,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstInt3                                                                                   $001B6E
;
; Exception in a test: interrupt level 3.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF12
; Uses:  D7
; Name:  ours. Apple: IntLevel3, USTStartUp.a:570
;---------------------------------------------------------------------------------------------------
TstInt3:
        MOVE.W    #$FF12,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstInt4                                                                                   $001B74
;
; Exception in a test: interrupt level 4, from the programmer's button. SR = $2700 stops this
; interrupt while the vectors of MEMTEST are in the RAM.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF13
; Uses:  D7
; Name:  ours. Apple: IntLevel4, USTStartUp.a:573
;---------------------------------------------------------------------------------------------------
TstInt4:
        MOVE.W    #$FF13,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstInt5                                                                                   $001B7A
;
; Exception in a test: interrupt level 5.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF14
; Uses:  D7
; Name:  ours. Apple: IntLevel5, USTStartUp.a:577
;---------------------------------------------------------------------------------------------------
TstInt5:
        MOVE.W    #$FF14,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstInt6                                                                                   $001B80
;
; Exception in a test: interrupt level 6.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF15
; Uses:  D7
; Name:  ours. Apple: IntLevel6, USTStartUp.a:583
;---------------------------------------------------------------------------------------------------
TstInt6:
        MOVE.W    #$FF15,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstInt7                                                                                   $001B86
;
; Exception in a test: interrupt level 7. The programmer's button makes level 4, and gives level 7
; only together with the VIA and the SCC. Of all these exceptions, only level 7 stops the tests,
; because it sets the flag `tmNMI`.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF16
; Uses:  D7
; Name:  ours. Apple: IntLevel7, USTStartUp.a:592
;---------------------------------------------------------------------------------------------------
TstInt7:
        MOVE.W    #$FF16,D7
        BSET      #tmNMI,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstFpBranch                                                                               $001B90
;
; Exception in a test: branch on an unordered condition in the FPU.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF17
; Uses:  D7
; Name:  ours. Apple: FPCP#1, USTStartUp.a:653
;---------------------------------------------------------------------------------------------------
TstFpBranch:
        MOVE.W    #$FF17,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstFpInexact                                                                              $001B96
;
; Exception in a test: inexact result in the FPU.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF18
; Uses:  D7
; Name:  ours. Apple: FPCP#2, USTStartUp.a:657
;---------------------------------------------------------------------------------------------------
TstFpInexact:
        MOVE.W    #$FF18,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstFpZeroDiv                                                                              $001B9C
;
; Exception in a test: zero divide in the FPU.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF19
; Uses:  D7
; Name:  ours. Apple: FPCP#3, USTStartUp.a:661
;---------------------------------------------------------------------------------------------------
TstFpZeroDiv:
        MOVE.W    #$FF19,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstFpUnderflow                                                                            $001BA2
;
; Exception in a test: underflow in the FPU.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF1A
; Uses:  D7
; Name:  ours. Apple: FPCP#4, USTStartUp.a:665
;---------------------------------------------------------------------------------------------------
TstFpUnderflow:
        MOVE.W    #$FF1A,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstFpOperand                                                                              $001BA8
;
; Exception in a test: operand error in the FPU.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF1B
; Uses:  D7
; Name:  ours. Apple: FPCP#5, USTStartUp.a:669
;---------------------------------------------------------------------------------------------------
TstFpOperand:
        MOVE.W    #$FF1B,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstFpOverflow                                                                             $001BAE
;
; Exception in a test: overflow in the FPU.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF1C
; Uses:  D7
; Name:  ours. Apple: FPCP#6, USTStartUp.a:673
;---------------------------------------------------------------------------------------------------
TstFpOverflow:
        MOVE.W    #$FF1C,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstFpNaN                                                                                  $001BB4
;
; Exception in a test: a NaN that gives an exception in the FPU.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF1D
; Uses:  D7
; Name:  ours. Apple: FPCP#7, USTStartUp.a:677
;---------------------------------------------------------------------------------------------------
TstFpNaN:
        MOVE.W    #$FF1D,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstMmuConfig                                                                              $001BBA
;
; Exception in a test: configuration error in the PMMU.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF1E
; Uses:  D7
; Name:  ours. Apple: PMMUConfig, USTStartUp.a:681
;---------------------------------------------------------------------------------------------------
TstMmuConfig:
        MOVE.W    #$FF1E,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstMmuIllegal                                                                             $001BC0
;
; Exception in a test: illegal operation in the PMMU.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF1F
; Uses:  D7
; Name:  ours. Apple: PMMUillegal, USTStartUp.a:685
;---------------------------------------------------------------------------------------------------
TstMmuIllegal:
        MOVE.W    #$FF1F,D7
        BRA.S     TstException

;---------------------------------------------------------------------------------------------------
; TstMmuAccess                                                                              $001BC6
;
; Exception in a test: access level error in the PMMU. All the handlers for exceptions end here, at
; `TstException`.
;
; The handler sets the flag `tmExcp` and goes back to the test. `StartTest1` reads it after a
; part of its tests. Interrupt level 7 does not go back: it goes to the Sad Mac.
;
; The end of the handler has an error for the 68000. After a bus or address error, the CPU puts 4
; more words on top of SR and PC. The RTE here does not remove them. Thus SR and PC get incorrect
; values, and the test does not continue.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF20, and the flag tmExcp
; Uses:  D7, SP, SR
; Name:  ours. Apple: PMMUAccess, USTStartUp.a:689
;---------------------------------------------------------------------------------------------------
TstMmuAccess:
        MOVE.W    #$FF20,D7
TstException:
        ; In Apple's source this is ExceptionHandler (USTStartUp.a:694).
        BSET      #tmExcp,D7
        BTST      #tmNMI,D7
        BEQ.S     TstMmuAccess.continue         ; not interrupt level 7
        MOVEA.W   #$2000,SP                     ; the same stack as in StartTest1
        JMP       Error1Handler(PC)
TstMmuAccess.continue:
        RTE                                     ; back to the test

;---------------------------------------------------------------------------------------------------
; StartTest1                                                                                $001BDE
;
; The power-on tests, the code after StartBoot. The order is: VIA, ROM checksum, SCSI chip, SWIM,
; data bus, first 1024 bytes of RAM, size of RAM, address lines. `RamTest` does the test of the
; other RAM.
;
; If all tests are good, the routine copies the exception vectors to RAM and goes to `StartInit1`.
; After an error it goes to the Sad Mac. If a jumper connects PA0 and PA1 of the VIA, the Macintosh
; does not start. It goes to the Test Manager, which gets commands from a test computer.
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
        MOVE.B    #9,vDIRA(A1)                  ; outputs: PA0 (sound volume) and PA3
        MOVE.B    vBufA(A1),D0
        BSET      #vSync,D0                     ; PA3 = 1: no clock from the modem port
        MOVE.B    D0,vBufA(A1)
        BTST      #tmExcp,D7
        BNE.W     Error1Handler
        ; Find the test jumper. If PA1 follows PA0 to 0 and to 1, there is a connection between
        ; them.
        LEA       VBase,A2
        MOVE.B    vBufA(A2),D0
        BCLR      #0,D0                         ; PA0 = 0
        MOVE.B    D0,vBufA(A2)
        MOVE.B    vBufA(A2),D0
        BTST      #1,D0
        BNE.S     StartTest1.rom                ; PA1 = 1: no jumper
        BSET      #0,D0                         ; PA0 = 1
        MOVE.B    D0,vBufA(A2)
        MOVE.B    vBufA(A2),D0
        BTST      #1,D0
        BEQ.S     StartTest1.rom                ; PA1 = 0: no jumper
        BSET      #tmTest,D7                    ; the jumper is there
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
        ; This is a patch in the place of 12 bytes of the ROM of the first SE. ReadRAMBanks reads the
        ; RAM, sets the error code tmErrData, and then goes to DataBusTest. A6 points to the word
        ; below. ReadRAMBanks adds the word to A6 to find DataBusTest. The test returns to .dataDone.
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
        BNE.S     StartTest1.jumper             ; the jumper is there: do not start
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
        ; With the jumper: send the message "no error" one time each second, and wait for commands.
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
; The RAM has the banks A and B. The routine does one test for each bank. Thus the major code gives
; the defective bank.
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
        LEA       $200000,A2                    ; more than 1 MB: bank A has 2 MB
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
; The start-up tests and RamTest go here after an error, and TstInt7 for interrupt level 7.
; With the test jumper, the Test Manager starts directly. Without it, the Sad Mac comes first.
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
; test number, a byte with the number of cycles (0 = 256), and 2 RAM addresses, start and end.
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
; Apple: OS/StartMgr/USTTestMgr.a:329-647. That version uses a table of commands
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
        ; Do the test until all cycles are complete. The low byte of D7 is the counter. The RAM
        ; size test changes A5, thus it can have only 1 cycle. It gives the size in D6, and for the
        ; code here this is an error.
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
        ; In Apple's source this is StopTest (USTTestMgr.a:540).
        BTST      #tmPram,D7
        BEQ.S     TestManager.noStore
        LEA       TestManager.noStore(PC),A6
        JMP       TMStoreResults(PC)            ; write D6 and D7 to the parameter RAM
TestManager.noStore:
        BTST      #tmBoot,D7
        BEQ.W     TMLeave
        RESET                                   ; reset the chips
        MOVEA.L   $0004,A0                      ; vector 1: StartTest1, from the table MEMTEST, but not after test 0, 1 or 3, or a RAM test of address 4
        JMP       (A0)
TestManager.maskRequest:
        MOVEQ     #0,D6
        MOVE.L    (A0),D7
        MOVEA.L   tmReqHigh(A0),A1
        MOVEA.L   tmReqLow(A0),A0
TMMaskCycle:
        ; In Apple's source this is cmd6 (USTTestMgr.a:571).
        ; Commands 5 and 6: bits 8-15 of D7 are the tests 0-7. Do each test that has its bit, in
        ; this order. An error ends the cycle, and the tests after it do not start.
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
        ; After an error without tmStop and tmLoop, the next cycle starts, and D6 keeps the bad bits.
        ; Tests 1, 2, 4, 5 and 6 only set bits in D6. If one of them is the first test of the mask,
        ; it thus gives an error again, also if its result is good. The tests after it do not start.
        ; An exception: tests 2 and 5 clear the high word of D6. Test 3 can have its bad bits only
        ; there.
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
        ; In Apple's source this is cmd2 (USTTestMgr.a:488).
        MOVE.W    (SP)+,D0                      ; ignore the saved SR: it stays $2700
        BRA.S     TMLeave.registers
TMSerial:
        ; In Apple's source this is TMEntry0 (USTTestMgr.a:1124).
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
;  *0 aaaaaaaa, *1 aaaaaaaa  set A0 or A1, the limits for a RAM test. *T changes A0
;  *2, *3  no function              *4  clear the result codes
;  *5  send the message each second *A, *H  numbers as hexadecimal digits, or as bytes
;  *R  send the result codes        *M  send the memory at the load address
;  *E  send the arguments back      *I  start the power-on tests again
;  *T ttttcccc ffff  do test t for c cycles, with the flags f
;
; After a command, the Test Manager sends `*`, the command, CR and LF. It sends back each letter
; that is not a command. The message is, for example, *APPLE*876543210000*2* for "no error": minor
; code, major code, and 2 for the SE.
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
        ; B: byte count for the next D or M, which count it down.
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
        CLR.W     D4                            ; a count of 0, or of $8000 and above, reads 1 byte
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
        ; compares the argument with 1, and a good checksum gives N, if it is not 1.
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
        ; G: call a program. First send the reply. The program returns through A6, and the code then
        ; sends the reply again.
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
        SWAP      D4                            ; the timer count is in the high word. This replaces the byte count of command B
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
        ; There is a fault here: the 2 values go through A0. They replace the start address from the
        ; command 0. Thus a RAM test starts at the address ttttcccc.
TMRestart.tryT:
        CMPI.B    #'T',D5
        BNE.W     TMRestart.invalid
        MOVEQ     #4,D2
        LEA       TMRestart.gotTest(PC),A6
        JMP       TMGetNBytes(PC)
TMRestart.gotTest:
        MOVEA.L   D1,A0
        MOVE.L    A0,USP
        MOVEQ     #2,D2
        LEA       TMRestart.gotFlags(PC),A6
        JMP       TMGetNBytes(PC)
TMRestart.gotFlags:
        MOVE.W    D1,D4
        MOVE.W    #$1C,D2                       ; low 4 bits to the flags tmStop, tmLoop, tmPram, tmBoot. The flags of the *T before this one also stay 1
        LSL.L     D2,D1
        OR.L      D1,D7
        BTST      #tmEcho,D7
        BEQ.S     TMRestart.cycle
        MOVE.L    USP,A0
        MOVE.L    A0,D0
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
        MOVE.L    USP,A0
        MOVE.L    A0,D1
        SWAP      D1                            ; test number
        MOVE.B    #'?',D5                       ; reply if there is no such test. A number of $8000 or more is negative here, and the test does not find it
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
        MOVE.L    USP,A0                        ; the low word is the number of cycles (0 = 65536)
        MOVE.L    A0,D1
        SUBQ.W    #1,D1
        MOVEA.L   D1,A0
        MOVE.L    A0,USP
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
        ; Send the message. The first byte of each text is its length - 1. The code changes A1 and
        ; D4.W. The commands 1 and B must then set them again.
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
        DC.B      $04,'*2*',$0D,$0A             ; 2 = Macintosh SE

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
        MOVE.B    #9,vDIRA(A1)                  ; outputs: PA0 and PA3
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
; first. The bytes stay there when the power is off. Only the test department of Apple uses them
; (USTTestMgr.a:858-866).
;
;   Byte 240-243: D7, the number of the test and its flags
;   Byte 244-247: D6, the bad bits
;   Byte 248-249: 'DH', the mark for results from the SE. The Mac II and the IIx write 'TH'
;   Byte 250-251: the sum of bytes 240 to 247
;   Byte 252-255: for tests that operate in RAM
;
; In:    D7.L  the first 4 bytes
;        D6.L  the next 4 bytes
;        A4    the return address. The code uses no stack
; Out:   D6 and D7 do not change. Each makes one full turn
; Uses:  D0-D5, A0, A5, A6
; Name:  ours, the last part of StoreResults in USTTestMgr.a:873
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
        MOVE.L    #'DH'<<16,D5                  ; the mark of the SE. The Mac II and the source of 1994 have 'TH'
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
; Name:  ours, SendToClk in ClockPRAMPrimitives.a:583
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
        ; byte is 1 for a read, and ANDI.W #$FF7F makes it a write.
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
; In:    D0.W  the address in units of 64 KB, 0 to $FF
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
        ; In Apple's source this is MaxTest (USTTestMgr.a:1028).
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
