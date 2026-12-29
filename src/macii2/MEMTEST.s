; MEMTEST.s
; The power-on tests, the test monitor, and the tests of the RAM and the ROM
; (OS/StartMgr/USTStartUp.a, USTTestMgr.a, STCritTests.a)
; $002806-$003A8A
;
; StartTest1 is the first large step after a reset. It makes sure that the ROM, the start of the RAM
; and the address lines are good, and then goes to StartInit1. The larger part of the file is the
; Test Manager. A test computer or a program can test the RAM and the ROM with it. The tests of the
; ROM and the RAM are at the end of this file.
;
; THE ORDER. The code is the number of the error in D7.
;
;     test ROM at $58000000    if it is there, it gets control.
;     VIA1                     code 6. The RAM comes to address 0.
;     jumper                   a connection from PA0 to PA1 of VIA1: a test computer has control.
;     ROM checksum             code 1.
;     SCSI chip, IWM           no code for these tests.
;     data bus                 code $E, with the RAM at address 0.
;     RAM below $400           code 2.
;     size of the RAM          no error possible. This also tells the GLUE chip where bank B starts.
;     data bus                 code 8, with the last 8 bytes of the RAM.
;     address lines            code 5.
;     RAM bank A, bank B       codes 3 and 4.
;
; The last line is RamTest. StartInit1 calls it for the last $300 bytes, and at a cold start for the
; RAM below $40000. At a cold start, BootRetry calls it for the other RAM.
;
; EXCEPTIONS. A 68020 finds its exception vectors through the register VBR. The first instructions
; put the address of the table MEMTEST into VBR. This table is in the ROM. Thus the exceptions have
; correct vectors before the first test of the RAM. Their handlers put a number from $FF01 to $FF20
; into the low word of D7, set the flag tmExcp, and go back to the test. The tests of VIA1, the SCSI
; chip and the IWM look only at this flag. But after a bus error, the 68020 does the same access
; again. If the cause stays, the exception occurs again without end. The programmer's switch goes to
; TestFailed, and the power switch sets the power off. If all is good, the vectors go to address 0,
; and VBR gets the value 0. With the jumper, this does not occur.
;
; REGISTERS. The RAM can be defective. Thus the code keeps its data in registers and uses no stack.
; A test returns with JMP (A6). RamTest and TestManager are different: they use the stack.
;
;     D7     low word: the major code. High word: the flags, tmMsgQ to tmBoot.
;     D6     the minor code: 0 = good ($87654321 with the jumper), or usually a mask of bad lines.
;     A0, A1 start and end of the RAM to test.
;     USP    keeps D7 while a sound plays, because the code does not use the user stack.
;
; HOW A RESULT GETS OUT. No screen is ready during StartTest1, because the screen is on a card.
; Thus the sound chip tells the user about an error. There are 4 sounds (SystemBeep.s):
;
;     ERRORBEEP1    an error in StartTest1, or interrupt level 7. The Test Manager starts.
;     ERRORBEEP2    RamTest: an error in the part of bank A, if the range is in the 2 banks.
;     ErrorBeep3    RamTest: an error in bank B, or in a range that is only in bank A.
;     ERRORBEEP4    the serial Test Manager starts, thus also after each of the sounds 1 to 3.
;
; After sound 2 or 3, the code goes to CritErr. It shows the Sad Mac only if a video card operates.
; After power-on this is not possible, because RamTest comes before the selection of a video card.
; With the jumper, there is no sound and no Sad Mac. If all tests are good, the Macintosh does not
; start. It sends a message about each second.
;
; THE TEST MANAGER has 2 entries. They use the same tests, from the table TJump:
;
;     TMRestart     It gets commands from the modem port at 9600 baud. *R sends the 2 codes, *T does
;                   a test, *G calls a program, *2 and *3 set the processor cache on and off. It
;                   keeps no data of its own in the RAM.
;     TestManager   The trap $A06B, for a program. It returns no result. With the flag tmPram it
;                   writes D7, D6, a mark and a sum to bytes 240-251 of the parameter RAM.
;
; The last part of this file, from ClkWpOff, has the tests for StartTest1 and the Test Manager. Only
; ClkWpOff is for the clock chip. The Test Manager uses it to write its results. The routines of the
; traps for the clock and the parameter RAM are in CLOCK.s.
;
; THE TESTS. StartTest1 and RamTest call some of them at the start-up. The Test Manager calls each
; test in the table TJump by its number. The start-up does not use tests 4 to 7. StartUpROMTest is
; for the start-up only, and has no number.
;
;     0  FindRAMSize    the size of the RAM.          4  RomTest       each of the 4 ROM chips.
;     1  DataBusTest    the 32 data lines.            5  RevMod3Test   the RAM from the top down.
;     2  Mod3Test       the RAM, a fast test.         6  ExtRAMTest    the RAM, a slow test.
;     3  AddrLineTest   the address lines.            7  NoTest        no test.
;
;     A0, A1  start of the RAM, and its end plus 1 (Mod3Test, RevMod3Test and ExtRAMTest).
;     A6      the return address, because a test uses no stack.
;     D6      the result, 0 = good. If not, it shows the defective parts, usually as a mask of the
;             32 data lines.
;
; Test 0 is different: it gives the size of the RAM in D6. For the Test Manager this is an error.
; The tests of the RAM write over the data in it.
;
; THE SIZE OF THE RAM. The RAM has 2 banks of 4 SIMMs, one SIMM for each byte of a long. Bank A
; starts at address 0. Bank B comes directly after bank A, thus its address changes with the size of
; bank A. The GLUE chip gets this size from bits 6 and 7 of port A of VIA2: 1, 4, 16 or 64 MB (the
; table BankASizes). FindRAMSize first writes the largest size there. Then it looks for RAM in the
; second half of bank A. If there is no RAM, it tries the next size. Then SizeMem looks for RAM at
; each address where the 2 banks can end. The first address without RAM is the size.
;
; IMAGES. If the RAM is smaller than its address space, the same RAM shows at more than one address.
; Such an image is no new RAM. Thus ProbeRAM writes to an address and also looks at the address
; where an image can show. AddrLineTest has a table with the correct address of the image for each
; size of the RAM. It writes directly above the RAM, and makes sure that the image is there. For 3
; sizes it makes sure that address 0 has no image.
;
; THE IDEA OF MOD3TEST. A usual test writes the RAM and compares each long. This one writes 3
; patterns again and again, and the exclusive OR of 2 of them gives the other one. Then each long
; changes the next long, 2 times. A bad bit moves with it to the end of the RAM, thus the test
; compares only the last 3 longs. RevMod3Test does the same from the top down.
;
; FAULTS. TestManager and ClkWpOff have faults.

MEMTEST:
        ; In Apple's source this is TMVectors (USTStartUp.a:447).
        ; The exception vectors for the power-on tests and the Test Manager. StartTest1 puts the
        ; address of this table into VBR. Thus the handlers below operate from the first test,
        ; before the RAM is good. After its tests, StartTest1 copies the table to address 0 and sets
        ; VBR to 0. Then SysErrInit writes other vectors.
        DC.L      $00002000                     ; 0: stack pointer. At a reset, the processor does not use it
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
; TstBusError                                                                               $002906
;
; Exception in a test: bus error. If the flag `tmBusErrOK` is set, the handler goes back to the test
; through A6, with the stack pointer from A5. StartTest1 sets it while it looks for a test ROM.
;
; The tests read the flag `tmExcp`, which these handlers set. StartTest1 puts the address of the
; table MEMTEST into VBR at its start. Thus the handlers operate from the first test.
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
        BRA.W     TstExcpEnd

;---------------------------------------------------------------------------------------------------
; TstAdrError                                                                               $002918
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
        BRA.W     TstExcpEnd

;---------------------------------------------------------------------------------------------------
; TstIllError                                                                               $002920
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
        BRA.W     TstExcpEnd

;---------------------------------------------------------------------------------------------------
; TstZerError                                                                               $002928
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
        BRA.W     TstExcpEnd

;---------------------------------------------------------------------------------------------------
; TstChkError                                                                               $002930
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
        BRA.W     TstExcpEnd

;---------------------------------------------------------------------------------------------------
; TstTrapV                                                                                  $002938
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
        BRA.W     TstExcpEnd

;---------------------------------------------------------------------------------------------------
; TstPrivError                                                                              $002940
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
        BRA.W     TstExcpEnd

;---------------------------------------------------------------------------------------------------
; TstTrace                                                                                  $002948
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
        BRA.W     TstExcpEnd

;---------------------------------------------------------------------------------------------------
; TstLineA                                                                                  $002950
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
        BRA.W     TstExcpEnd

;---------------------------------------------------------------------------------------------------
; TstLineF                                                                                  $002958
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
        BRA.W     TstExcpEnd

;---------------------------------------------------------------------------------------------------
; TstNotAssigned                                                                            $002960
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
        BRA.W     TstExcpEnd

;---------------------------------------------------------------------------------------------------
; TstCpProtocol                                                                             $002968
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
        BRA.S     TstExcpEnd

;---------------------------------------------------------------------------------------------------
; TstFormat                                                                                 $00296E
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
        BRA.S     TstExcpEnd

;---------------------------------------------------------------------------------------------------
; TstSpurInt                                                                                $002974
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
        BRA.S     TstExcpEnd

;---------------------------------------------------------------------------------------------------
; TstTrapN                                                                                  $00297A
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
        BRA.S     TstExcpEnd

;---------------------------------------------------------------------------------------------------
; TstInt1                                                                                   $002980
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
        BRA.S     TstExcpEnd

;---------------------------------------------------------------------------------------------------
; TstInt2                                                                                   $002986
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
        BRA.S     TstExcpEnd

;---------------------------------------------------------------------------------------------------
; TstInt3                                                                                   $00298C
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
        BRA.S     TstExcpEnd

;---------------------------------------------------------------------------------------------------
; TstInt4                                                                                   $002992
;
; Exception in a test: interrupt level 4.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF13
; Uses:  D7
; Name:  ours. Apple: IntLevel4, USTStartUp.a:573
;---------------------------------------------------------------------------------------------------
TstInt4:
        MOVE.W    #$FF13,D7
        BRA.S     TstExcpEnd

;---------------------------------------------------------------------------------------------------
; TstInt5                                                                                   $002998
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
        BRA.S     TstExcpEnd

;---------------------------------------------------------------------------------------------------
; TstInt6                                                                                   $00299E
;
; Exception in a test: interrupt level 6, the power switch. TstExcpEnd switches off the power, and
; the code does not return.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF15
; Uses:  D7
; Name:  ours. Apple: IntLevel6, USTStartUp.a:583
;---------------------------------------------------------------------------------------------------
TstInt6:
        MOVE.W    #$FF15,D7
        BRA.S     TstExcpEnd

;---------------------------------------------------------------------------------------------------
; TstInt7                                                                                   $0029A4
;
; Exception in a test: interrupt level 7, from the programmer's button. This exception stops the
; tests and starts the Test Manager, because it sets the flag `tmNMI`.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF16
; Uses:  D7
; Name:  ours. Apple: IntLevel7, USTStartUp.a:592
;---------------------------------------------------------------------------------------------------
TstInt7:
        MOVE.W    #$FF16,D7
        BSET      #tmNMI,D7
        BRA.S     TstExcpEnd

;---------------------------------------------------------------------------------------------------
; TstFpBranch                                                                               $0029AE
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
        BRA.S     TstExcpEnd

;---------------------------------------------------------------------------------------------------
; TstFpInexact                                                                              $0029B4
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
        BRA.S     TstExcpEnd

;---------------------------------------------------------------------------------------------------
; TstFpZeroDiv                                                                              $0029BA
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
        BRA.S     TstExcpEnd

;---------------------------------------------------------------------------------------------------
; TstFpUnderflow                                                                            $0029C0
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
        BRA.S     TstExcpEnd

;---------------------------------------------------------------------------------------------------
; TstFpOperand                                                                              $0029C6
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
        BRA.S     TstExcpEnd

;---------------------------------------------------------------------------------------------------
; TstFpOverflow                                                                             $0029CC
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
        BRA.S     TstExcpEnd

;---------------------------------------------------------------------------------------------------
; TstFpNaN                                                                                  $0029D2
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
        BRA.S     TstExcpEnd

;---------------------------------------------------------------------------------------------------
; TstMmuConfig                                                                              $0029D8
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
        BRA.S     TstExcpEnd

;---------------------------------------------------------------------------------------------------
; TstMmuIllegal                                                                             $0029DE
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
        BRA.S     TstExcpEnd

;---------------------------------------------------------------------------------------------------
; TstMmuAccess                                                                              $0029E4
;
; Exception in a test: access level error in the PMMU. All the handlers for exceptions end
; here, but not TstBusError for a permitted bus error.
;
; The handler sets the flag `tmExcp` and goes back to the test. `StartTest1` reads it after a part
; of its tests. 2 exceptions do not go back. Interrupt level 7 goes to TestFailed, which plays a
; sound and starts the Test Manager. Interrupt level 6 is the power switch: the code switches off
; the power.
;
; After a bus error, the RTE does the failed access again. If the cause stays, the exception occurs
; again, without end.
;
; In:    D7    flags of the Test Manager
; Out:   D7.W  $FF20, and the flag tmExcp
; Uses:  D7, SP, SR
; Name:  ours. Apple: PMMUAccess, USTStartUp.a:689
;---------------------------------------------------------------------------------------------------
TstMmuAccess:
        MOVE.W    #$FF20,D7
TstExcpEnd:
        CMPI.W    #$FF15,D7                     ; interrupt level 6, the power switch?
        BNE.S     TstException
        LEA       $50F02000,A0                  ; VIA2
        BSET      #v2PowerOff,vDIRB(A0)         ; the pin is an output
        BCLR      #v2PowerOff,vBufB(A0)         ; 0 = power off
TstMmuAccess.wait:
        BRA.S     TstMmuAccess.wait             ; until the power is off
TstException:
        ; In Apple's source this is ExceptionHandler (USTStartUp.a:694).
        BSET      #tmExcp,D7
        BTST      #tmNMI,D7
        BEQ.S     TstMmuAccess.continue         ; not the programmer's button
        MOVEA.W   #$2000,SP                     ; the same stack as in StartTest1
        JMP       TestFailed(PC)
TstMmuAccess.continue:
        RTE                                     ; back to the test

;---------------------------------------------------------------------------------------------------
; StartTest1                                                                                $002A14
;
; The power-on tests, the code after StartBoot. The order is: test ROM, VIA, ROM checksum, SCSI
; chip, IWM, data bus, first 1024 bytes of RAM, size of RAM, data bus at the end of the RAM, address
; lines. `RamTest` does the test of the other RAM.
;
; If all tests are good, the routine copies the exception vectors to RAM and goes to `StartInit1`.
; After an error it goes to `TestFailed`. If a jumper connects PA0 and PA1 of VIA1, the Macintosh
; does not start. It goes to the Test Manager, which gets commands from a test computer.
;
; Until the end of the RAM tests the code uses no stack. Each test returns through A6. D7 has flags
; in the high word and the major error code in the low word.
;
; In:    none
; Out:   to StartInit1: A6 = end of RAM, SP = $400, D6 = D7 = 0
; Uses:  all
;---------------------------------------------------------------------------------------------------
StartTest1:
        MOVEA.W   #$2000,SP
        MOVEQ     #0,D7                         ; no flags, no error
        MOVEQ     #0,D6                         ; no minor code
        ; The vectors come from a table in the ROM from the first instruction on. The exception
        ; frames go to $2000. The RAM is there only after vOverlay is 0, and no test examined it.
        LEA       MEMTEST(PC),A0
        MOVEC     A0,VBR
        ; Is there a test ROM at $58000000? It starts with $AAAA5555 and the address of its code. A
        ; read without a test ROM can cause a bus error. Then TstBusError continues at A6 with the
        ; SP from A5.
        MOVEA.L   SP,A5
        LEA       StartTest1.noTestRom(PC),A6
        BSET      #tmBusErrOK,D7                ; a bus error is permitted here
        MOVE.L    #-$5555AAAB,D1                ; $AAAA5555
        MOVE.L    $58000000,D0
        CMP.L     D1,D0
        BNE.S     StartTest1.noTestRom
        MOVEM.L   $58000000,D0/A0               ; A0 = its code
        JMP       (A0)
        ; The VIA, code 6. The test is that no exception occurs, thus the chip answers.
StartTest1.noTestRom:
        BCLR      #tmBusErrOK,D7                ; from here a bus error is an error
        MOVEQ     #0,D1
        MOVE.W    #tmErrVIA1,D7
        LEA       $50F00000,A1                  ; VIA1
        MOVE.B    #$3D,vDIRA(A1)                ; PA0 and PA2 to PA5 are outputs
        MOVE.B    vBufA(A1),D0
        BCLR      #vOverlay,D0                  ; the RAM comes to address 0
        BCLR      #vSync,D0                     ; the internal clock for channel A of the SCC
        MOVE.B    D0,vBufA(A1)
        BTST      #tmExcp,D7
        BNE.W     TestFailed                    ; an exception occurred
        ; Is there a jumper from PA0 to PA1? Then PA1 has the same value as PA0.
        LEA       $50F00000,A2                  ; VIA1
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
        BNE.W     TestFailed
        ; Read 1 register of the SCSI chip and 2 of the IWM. Again, the test is that no exception
        ; occurs. These tests have no major code. The exception gives the code.
        CLR.W     D7
        LEA       $50F10000,A2                  ; the SCSI chip on a board of revision 8 or later
        LEA       $50F00000,A0                  ; VIA1
        BTST      #vRev8Bd,vBufA(A0)
        BEQ.S     StartTest1.haveSCSI
        LEA       $50F10000,A2                  ; the board before revision 8: the same address
StartTest1.haveSCSI:
        MOVE.B    sICR(A2),D0
        BTST      #tmExcp,D7
        BNE.W     TestFailed
        LEA       $50F16000,A2                  ; the IWM on a board of revision 8 or later
        LEA       $50F00000,A0                  ; VIA1
        BTST      #vRev8Bd,vBufA(A0)
        BEQ.S     StartTest1.haveIWM
        LEA       $50F1C000,A2                  ; the IWM on a board before revision 8
StartTest1.haveIWM:
        TST.B     q7L(A2)
        MOVE.B    q6H(A2),D0
        BTST      #tmExcp,D7
        BNE.W     TestFailed
        ; The data bus, code $E, with the RAM from address 0.
        MOVE.W    #tmErrData,D7                 ; test $E: data bus
        SUBA.L    A0,A0
        LEA       StartTest1.dataDone(PC),A6
        JMP       DataBusTest(PC)
StartTest1.dataDone:
        TST.L     D6
        BNE.W     TestFailed
        BTST      #tmExcp,D7
        BNE.W     TestFailed
        ; Test 2: the RAM from 0 to $400, for the exception vectors and the stack.
        MOVE.W    #tmErrRAMX,D7
        SUBA.L    A0,A0                         ; A0 = start
        LEA       mnStackSize,A1                ; A1 = end
        LEA       StartTest1.ramDone(PC),A6
        JMP       Mod3Test(PC)
StartTest1.ramDone:
        TST.L     D6
        BNE.W     TestFailed
        BTST      #tmExcp,D7
        BNE.W     TestFailed
        ; The size of the RAM. This also sets the RAM bits of VIA2 for the GLUE chip.
        CLR.W     D7                            ; find the size of the RAM
        LEA       StartTest1.sizeDone(PC),A6
        JMP       FindRAMSize(PC)
StartTest1.sizeDone:
        MOVEA.L   D6,SP                         ; D6 = the size = the end of the RAM. SP keeps it
        MOVEQ     #0,D6
        ; The data bus again, code 8, with the last 8 bytes of the RAM. If there are 2 banks, they
        ; are in bank B (ErrRAMC, STEqu.a:186).
        MOVE.W    #8,D7
        MOVEA.L   SP,A0
        SUBQ.W    #8,A0
        LEA       StartTest1.highDone(PC),A6
        JMP       DataBusTest(PC)
StartTest1.highDone:
        TST.L     D6                            ; D6 = 0: no error
        BNE.W     TestFailed
        MOVE.W    #tmErrAddr,D7                 ; test 5: address lines
        MOVEA.L   SP,A0
        LEA       StartTest1.addrDone(PC),A6
        JMP       AddrLineTest(PC)
StartTest1.addrDone:
        TST.L     D6
        BNE.W     TestFailed
        CLR.W     D7
        BTST      #tmTest,D7
        BNE.S     StartTest1.jumper             ; the jumper is there: do not start
        ; No error. From here on, the code can use the stack and exceptions. The vectors go to
        ; address 0.
        MOVEA.L   SP,A6                         ; A6 = end of RAM
        MOVEA.W   #$400,SP
        LEA       MEMTEST(PC),A0
        SUBA.L    A1,A1                         ; vectors 0-63
        MOVE.W    #$40,D0
        SUBQ.W    #1,D0
StartTest1.vector:
        MOVE.L    (A0)+,(A1)+
        DBF       D0,StartTest1.vector
        MOVEQ     #0,D0
        MOVEC     D0,VBR                        ; from here the vectors at 0 operate
        MOVE.W    #$2500,SR                     ; only the power switch and the programmer's switch can interrupt
        JMP       StartInit1(PC)
StartTest1.jumper:
        TST.W     D7
        BNE.S     StartTest1.toManager          ; does not occur: the code at the start of this step clears D7.W
        MOVE.L    #$87654321,D6                 ; minor code for "good"
StartTest1.toManager:
        BRA.W     TestFailed                    ; the result goes to the test computer

;---------------------------------------------------------------------------------------------------
; RamTest                                                                                   $002BBC
;
; Tests a part of the RAM. `StartInit1` calls it for the last $300 bytes. At a cold start, it also
; calls it for the RAM below $40000, and `BootRetry` calls it for the other RAM. After an error,
; there is a sound and no return. CritErr shows the Sad Mac only if a video card is ready.
;
; The RAM has the banks A and B. The routine does one test for each bank. Thus the major code gives
; the defective bank.
;
; In:    A0    start
;        A1    end
; Out:   none
; Uses:  none
;---------------------------------------------------------------------------------------------------
RamTest:
        MOVEM.L   D0-A6,-(SP)
        MOVE.W    SR,-(SP)
        MOVEQ     #0,D7
        MOVE.W    #$2500,SR                     ; only the power switch and the programmer's switch can interrupt
        MOVEC     VBR,D0
        MOVE.L    D0,-(SP)
        LEA       MEMTEST(PC),A2                ; the vectors of the tests, in the ROM
        MOVEC     A2,VBR
        CLR.W     D0
        LEA       $50F02000,A2                  ; VIA2
        MOVE.B    vBufA(A2),D0                  ; bits 6 and 7 = the size of the chips in bank A
        ANDI.B    #$C0,D0
        LSR.B     #4,D0                         ; 4 bytes for each size
        LEA       BankASizes(PC),A2
        MOVEA.L   0(A2,D0.W),A2                 ; A2 = the end of bank A
        CMPA.L    A0,A1
        BLE.S     RamTest.empty                 ; no RAM to test
        MOVEQ     #0,D6
        MOVE.W    #tmErrRAMA,D7
        CMPA.L    A1,A2
        BGE.S     RamTest.lastPart              ; all in A
        CMPA.L    A0,A2
        BLE.S     RamTest.bankB                 ; all in B
        MOVEM.L   A0-A2,-(SP)
        MOVEA.L   A2,A1                         ; only the part in A
        LEA       RamTest.bankADone(PC),A6
        JMP       Mod3Test(PC)
RamTest.bankADone:
        TST.L     D6
        BNE.W     BankAFailed
        MOVEM.L   (SP)+,A0-A2
        MOVEA.L   A2,A0                         ; then the part in B
RamTest.bankB:
        MOVE.W    #tmErrRAMB,D7
RamTest.lastPart:
        LEA       RamTest.done(PC),A6
        JMP       Mod3Test(PC)
RamTest.done:
        TST.L     D6
        BNE.W     BankBFailed                   ; this error has the sound of bank B, also if the full range is in A
RamTest.empty:
        MOVE.L    (SP)+,D0                      ; the vectors as before
        MOVEC     D0,VBR
        MOVE.W    (SP)+,SR
        MOVEM.L   (SP)+,D0-A6
        RTS
TestFailed:
        ; TestFailed. The tests of StartTest1 come here after an error, and with the jumper also
        ; after good tests. TstException comes here after interrupt level 7. In StartTest1, no
        ; video card operates, thus a sound tells about the error. Then the Test Manager starts.
        BTST      #tmTest,D7
        BNE.S     RamTest.jumperThere           ; the jumper is there: no sound
        MOVEC     D7,USP                        ; USP keeps D7, because the sound changes it
        LEA       $50F14000,A3                  ; the sound chip on a board of revision 8 or later
        LEA       $50F00000,A0                  ; VIA1
        BTST      #vRev8Bd,vBufA(A0)
        BEQ.S     RamTest.haveASC1
        LEA       $50F18000,A3                  ; the sound chip on a board before revision 8
RamTest.haveASC1:
        LEA       RamTest.sound1Done(PC),A6
        JMP       ERRORBEEP1(PC)
RamTest.sound1Done:
        MOVEC     USP,D7
        BRA.W     TMRestart
        ; The jumper: send the result to the test computer each second.
RamTest.jumperThere:
        BSET      #tmMsgQ,D7
        BSET      #tmTimer,D7
        MOVE.W    #tmSecond,D4
        SWAP      D4
        LEA       RamTest.timerOn(PC),A6
        JMP       TMStartTimer(PC)
RamTest.timerOn:
        MOVEQ     #1,D0                         ; the cache on
        MOVEC     D0,CACR
        BRA.W     TMRestart

;---------------------------------------------------------------------------------------------------
; Error1Handler                                                                             $002C90
;
; The end of a test after an error. No code of this ROM calls this entry. The tests go to
; `TestFailed`, and RamTest goes to the 2 parts after this routine.
;
; BankAFailed and BankBFailed: RamTest goes there after an error. They play the sound for the bank
; and then go to CritErr.
;
; In:    D7    flags and major code
;        D6    minor code
; Out:   does not return
; Uses:  all
; Name:  Apple, USTPostProc.a:171
;---------------------------------------------------------------------------------------------------
Error1Handler:
        BTST      #tmTest,D7
        BNE.S     Error1Handler.manager
        JMP       CritErr(PC)
Error1Handler.manager:
        BRA.W     TMRestart
BankAFailed:
        MOVEC     D7,USP                        ; USP keeps D7, because the sound changes it
        LEA       $50F14000,A3                  ; the sound chip on a board of revision 8 or later
        LEA       $50F00000,A0                  ; VIA1
        BTST      #vRev8Bd,vBufA(A0)
        BEQ.S     Error1Handler.haveASC2
        LEA       $50F18000,A3                  ; the sound chip on a board before revision 8
Error1Handler.haveASC2:
        LEA       Error1Handler.sound2Done(PC),A6
        JMP       ERRORBEEP2(PC)
Error1Handler.sound2Done:
        MOVEC     USP,D7
        JMP       CritErr(PC)
BankBFailed:
        MOVEC     D7,USP
        LEA       $50F14000,A3                  ; the same as above, with a different sound
        LEA       $50F00000,A0                  ; VIA1
        BTST      #vRev8Bd,vBufA(A0)
        BEQ.S     Error1Handler.haveASC3
        LEA       $50F18000,A3
Error1Handler.haveASC3:
        LEA       Error1Handler.sound3Done(PC),A6
        JMP       ErrorBeep3(PC)
Error1Handler.sound3Done:
        MOVEC     USP,D7
        JMP       CritErr(PC)
        DC.L      $44414831                     ; the characters 'DAH1'. DAH are the initials of Dave Holzer (USTTestMgr.a:6)

;---------------------------------------------------------------------------------------------------
; TestManager                                                                               $002CFE
;
; The trap _TestManager ($A06B). Does the tests of the ROM for a program. The request is a record: a
; word of flags, a byte with the test number, a byte with the number of cycles (0 = 256), and 2 RAM
; addresses, start and end.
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
; An error: the routine sets VBR to the vectors of the tests and does not put it back. After the
;           return, each exception and each interrupt goes to these vectors. Their code does not
;           clear the source of an interrupt. Thus the first interrupt occurs again and again, and
;           the machine stops.
;
; In:    D0.W  command
;        A0    the request, for commands 0 and 5
;        D7, A0, A1, D6 = 0  the values, for commands 4 and 6
; Out:   none
; Uses:  none. Command 2: SR = $2500
; Apple: OS/StartMgr/USTTestMgr.a:329-647
;---------------------------------------------------------------------------------------------------
TestManager:
        MOVEM.L   D0-A6,-(SP)
        MOVE.W    SR,-(SP)
        LEA       MEMTEST(PC),A2
        MOVEC     A2,VBR                        ; no code puts the old value back
        MOVE.W    #$2500,SR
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
        ; test changes A5, thus it can have only 1 cycle.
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
        MOVEA.L   $0004,A0                      ; the RESET puts the ROM at address 0: this is ROMResetEntry, from the ROM header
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
        BNE.W     TMTestsDone
TMMaskNext:
        ; After an error without tmStop and tmLoop, the next cycle starts, and D6 keeps the bad
        ; bits. Tests 1, 2, 4, 5 and 6 only set bits in D6. If one of them is the first test of the
        ; mask, it thus gives an error again, also if its result is good. The tests after it do not
        ; start.
        SUBQ.B    #1,D7
        BNE.W     TMMaskCycle
        BCLR      #15,D7                        ; bit of test 7
        BNE.W     TMMaskCycle
        BRA.W     TMTestsDone
TMLeave:
        MOVE.W    (SP)+,SR
TestManager.leave:
        MOVEM.L   (SP)+,D0-A6
        RTS
TMIntsOff:
        ; In Apple's source this is cmd2 (USTTestMgr.a:488).
        MOVE.W    (SP)+,D0                      ; ignore the saved SR: it stays $2500
        BRA.S     TestManager.leave
        DC.L      $44414832                     ; the characters 'DAH2'
TMSerial:
        ; In Apple's source this is TMEntry0 (USTTestMgr.a:1124).
        MOVEQ     #0,D6                         ; no error, no flags
        MOVEQ     #0,D7
TMENTRY1:
TMRestart:
        ; TMRestart, the serial Test Manager. It is the last step after the Sad Mac. It gets
        ; commands from a test computer at the modem port, with 9600 baud. Each command starts with
        ; `*` and a letter or digit.
        ; *S stops the message. *L aaaaaaaa sets the load address. *B nnnn sets the byte count. *D
        ; reads data to the load address, and *C ssssssss examines their sum. *G aaaaaaaa calls a
        ; program.
        ; *0 aaaaaaaa and *1 aaaaaaaa set A0 and A1, the limits for a RAM test. *2 and *3 set the
        ; cache of the processor on and off. *4 clears the result codes. *5 sends the message each
        ; second. *6 resets the chips.
        ; *A and *H select numbers as hexadecimal digits, or as bytes. *R sends the result codes. *M
        ; sends the memory at the load address. *E sends the arguments back. *I starts the power-on
        ; tests again.
        ; *T ttttcccc ffff does test t for c cycles (0 = 65536), with the flags f.
        ; After a command, it sends `*`, the command, CR and LF. It sends back each letter that is
        ; not a command. The message for "no error" is *APPLE*876543210000*1*: minor code, major
        ; code, and 1 for this machine.
        ; The code uses no RAM. D7 has the flags and the major code, and D6 the minor code or the
        ; sum. A4 has the load address. D4 has the timer count and the byte count. Apple:
        ; USTTestMgr.a:1083-1935.
        BTST      #tmTest,D7
        BNE.S     TestManager.setVectors        ; the jumper is there: no sound
        MOVEC     D7,USP                        ; USP keeps D7, because the sound changes it
        LEA       $50F14000,A3                  ; the sound chip on a board of revision 8 or later
        LEA       $50F00000,A0                  ; VIA1
        BTST      #vRev8Bd,vBufA(A0)
        BEQ.S     TestManager.haveASC4
        LEA       $50F18000,A3                  ; the sound chip on a board before revision 8
TestManager.haveASC4:
        LEA       TestManager.sound4Done(PC),A6
        JMP       ERRORBEEP4(PC)
TestManager.sound4Done:
        MOVEC     USP,D7
TestManager.setVectors:
        LEA       MEMTEST(PC),A0
        MOVEC     A0,VBR
TMStartCmds:
        MOVE.W    #$2500,SR
        MOVEQ     #0,D5                         ; no command
        LEA       TestManager.main(PC),A6
        JMP       TMInitSCC(PC)                 ; initialize the SCC
        ; The loop of the Test Manager: read a letter, do its command, and send the message if
        ; necessary.
TestManager.main:
        LEA       TestManager.input(PC),A6
        JMP       TMGetChar(PC)
TestManager.input:
        TST.W     D5
        BMI.W     TestManager.message           ; no input
        ANDI.B    #$7F,D5                       ; 7 bits
        CMPI.B    #'*',D5
        BNE.S     TestManager.notStar
        BSET      #tmStar,D7                    ; the next letter is a command
        BRA.W     TestManager.message
TestManager.notStar:
        BTST      #tmStar,D7
        BEQ.W     TestManager.invalid           ; not a command: send it back
        BCLR      #tmStar,D7
        ; S: stop the message.
        CMPI.B    #'S',D5
        BNE.S     TestManager.tryL
        BCLR      #tmMsgQ,D7
        BCLR      #tmTimer,D7
        BRA.W     TestManager.reply
        ; L: load address. If echo is on, the commands L, B, 0, 1 and T send their arguments back.
TestManager.tryL:
        CMPI.B    #'L',D5
        BNE.S     TestManager.tryB
        MOVEQ     #4,D2
        LEA       TestManager.gotL(PC),A6
        JMP       TMGetNBytes(PC)
TestManager.gotL:
        MOVEA.L   D1,A4                         ; A4 = load address
        BTST      #tmEcho,D7
        BEQ.W     TestManager.reply
        BCLR      #tmCrLf,D7
        MOVE.L    D1,D0
        MOVEQ     #4,D2
        LEA       TestManager.reply(PC),A6
        JMP       TMPutNBytes(PC)
        ; B: byte count for the next D or M, which count it down.
TestManager.tryB:
        CMPI.B    #'B',D5
        BNE.S     TestManager.tryD
        MOVEQ     #2,D2
        LEA       TestManager.gotB(PC),A6
        JMP       TMGetNBytes(PC)
TestManager.gotB:
        MOVE.W    D1,D4
        BTST      #tmEcho,D7
        BEQ.W     TestManager.reply
        BCLR      #tmCrLf,D7
        MOVE.L    D1,D0
        MOVEQ     #2,D2
        LEA       TestManager.reply(PC),A6
        JMP       TMPutNBytes(PC)
        ; D: read data to the load address. D6 = sum of the bytes.
TestManager.tryD:
        CMPI.B    #'D',D5
        BNE.S     TestManager.tryC
        MOVEQ     #0,D6
        SUBQ.W    #1,D4
        BGE.S     TestManager.data
        CLR.W     D4                            ; a count of 0, or of $8000 and above, reads 1 byte
TestManager.data:
        MOVE.W    #1,D2
        LEA       TestManager.gotByte(PC),A6
        JMP       TMGetNBytes(PC)
TestManager.gotByte:
        MOVE.B    D1,(A4)+
        MOVEQ     #0,D0
        MOVE.B    D1,D0
        ADD.L     D0,D6
        DBF       D4,TestManager.data
        BRA.W     TestManager.reply
        ; C: compare the checksum. The reply is G for good, or N for not good, not C.
TestManager.tryC:
        CMPI.B    #'C',D5
        BNE.S     TestManager.tryG
        MOVEQ     #4,D2
        LEA       TestManager.gotC(PC),A6
        JMP       TMGetNBytes(PC)
TestManager.gotC:
        SWAP      D5
        MOVE.B    #'G',D5
        SWAP      D5
        EOR.L     D1,D6
        BEQ.W     TestManager.reply
        SWAP      D5
        MOVE.B    #'N',D5
        SWAP      D5
        BRA.W     TestManager.reply
        ; G: call a program. First send the reply. The program returns through A6, and
        ; the code then sends the reply again.
TestManager.tryG:
        CMPI.B    #'G',D5
        BNE.S     TestManager.try0
        MOVEQ     #4,D2
        LEA       TestManager.gotG(PC),A6
        JMP       TMGetNBytes(PC)
TestManager.gotG:
        MOVEA.L   D1,A3                         ; A3 = the program
        MOVE.B    #'*',D0
        LEA       TestManager.sendG(PC),A6
        JMP       TMOutChar(PC)
TestManager.sendG:
        MOVE.B    #'G',D0
        LEA       TestManager.sendEnd(PC),A6
        JMP       TMOutChar(PC)
TestManager.sendEnd:
        BSET      #tmCrLf,D7
        MOVEQ     #0,D2                         ; only CR and LF
        LEA       TestManager.callIt(PC),A6
        JMP       TMPutNBytes(PC)
TestManager.callIt:
        BCLR      #tmCrLf,D7
        LEA       TestManager.reply(PC),A6
        JMP       (A3)                          ; D0-D7 and A0-A4 have the values of the Test Manager
        ; 0 and 1: set A0 and A1.
TestManager.try0:
        CMPI.B    #'0',D5
        BNE.S     TestManager.try1
        MOVEQ     #4,D2
        LEA       TestManager.got0(PC),A6
        JMP       TMGetNBytes(PC)
TestManager.got0:
        MOVEA.L   D1,A0
        BTST      #tmEcho,D7
        BEQ.W     TestManager.reply
        BCLR      #tmCrLf,D7
        MOVE.L    D1,D0
        MOVEQ     #4,D2
        LEA       TestManager.reply(PC),A6
        JMP       TMPutNBytes(PC)
TestManager.try1:
        CMPI.B    #'1',D5
        BNE.S     TestManager.try2
        MOVEQ     #4,D2
        LEA       TestManager.got1(PC),A6
        JMP       TMGetNBytes(PC)
TestManager.got1:
        MOVEA.L   D1,A1
        BTST      #tmEcho,D7
        BEQ.W     TestManager.reply
        BCLR      #tmCrLf,D7
        MOVE.L    D1,D0
        MOVEQ     #4,D2
        LEA       TestManager.reply(PC),A6
        JMP       TMPutNBytes(PC)
        ; 2 and 3: the cache of the processor on and off.
TestManager.try2:
        CMPI.B    #'2',D5
        BNE.S     TestManager.try3
        MOVEQ     #1,D0                         ; enable the cache
        MOVEC     D0,CACR
        BRA.W     TestManager.reply
TestManager.try3:
        CMPI.B    #'3',D5
        BNE.S     TestManager.try4
        MOVEQ     #0,D0                         ; disable the cache
        MOVEC     D0,CACR
        BRA.W     TestManager.reply
        ; 4: clear the result codes.
TestManager.try4:
        CMPI.B    #'4',D5
        BNE.S     TestManager.try5
        CLR.W     D7                            ; no major code
        MOVEQ     #0,D6                         ; no minor code
        BRA.W     TestManager.reply
        ; 5: send the message each second.
TestManager.try5:
        CMPI.B    #'5',D5
        BNE.S     TestManager.try6
        BSET      #tmTimer,D7
        BSET      #tmMsgQ,D7
        MOVE.W    #tmSecond,D4
        SWAP      D4                            ; the timer count is in the high word. This replaces the byte count of command B
        LEA       TestManager.reply(PC),A6
        JMP       TMStartTimer(PC)              ; start the timer
        ; 6: reset the chips. The SCC keeps no values, thus the next letters are lost until
        ; TMInitSCC operates again.
TestManager.try6:
        CMPI.B    #'6',D5
        BNE.S     TestManager.tryA
        RESET
        BRA.W     TestManager.reply
        ; A and H: the form of the numbers, hexadecimal digits or bytes.
TestManager.tryA:
        CMPI.B    #'A',D5
        BNE.S     TestManager.tryH
        BSET      #tmAscii,D7
        BRA.W     TestManager.reply
TestManager.tryH:
        CMPI.B    #'H',D5
        BNE.S     TestManager.tryR
        BCLR      #tmAscii,D7
        BRA.W     TestManager.reply
        ; R: send the minor code, then the major code.
TestManager.tryR:
        CMPI.B    #'R',D5
        BNE.S     TestManager.tryM
        BCLR      #tmCrLf,D7
        MOVE.L    D6,D0
        MOVEQ     #4,D2
        LEA       TestManager.sendMajor(PC),A6
        JMP       TMPutNBytes(PC)
TestManager.sendMajor:
        BCLR      #tmCrLf,D7
        MOVE.W    D7,D0
        MOVEQ     #2,D2
        LEA       TestManager.reply(PC),A6
        JMP       TMPutNBytes(PC)
        ; M: send the memory, each long word with CR and LF.
TestManager.tryM:
        CMPI.B    #'M',D5
        BNE.S     TestManager.tryE
        ASR.W     #2,D4                         ; bytes to long words
        SUBQ.W    #1,D4
        BGE.S     TestManager.dump
        CLR.W     D4
TestManager.dump:
        BSET      #tmCrLf,D7
TestManager.dumpLong:
        MOVE.L    (A4)+,D0
        LEA       TestManager.dumpNext(PC),A6
        MOVEQ     #4,D2
        JMP       TMPutNBytes(PC)
TestManager.dumpNext:
        DBF       D4,TestManager.dumpLong
        BRA.W     TestManager.reply
        ; E: send each argument back.
TestManager.tryE:
        CMPI.B    #'E',D5
        BNE.S     TestManager.tryI
        BSET      #tmEcho,D7
        BRA.W     TestManager.reply
        ; I: start the power-on tests again.
TestManager.tryI:
        CMPI.B    #'I',D5
        BNE.S     TestManager.tryT
        JMP       StartTest1(PC)
        ; T: do a test. The arguments are the test number, the number of cycles, and the flags. The
        ; user stack pointer keeps the first 2 values, because no other register is free.
TestManager.tryT:
        CMPI.B    #'T',D5
        BNE.W     TestManager.invalid
        MOVEQ     #4,D2
        LEA       TestManager.gotTest(PC),A6
        JMP       TMGetNBytes(PC)
TestManager.gotTest:
        MOVEC     D1,USP
        MOVEQ     #2,D2
        LEA       TestManager.gotFlags(PC),A6
        JMP       TMGetNBytes(PC)
TestManager.gotFlags:
        MOVE.W    D1,D4
        MOVE.W    #$1C,D2                       ; low 4 bits to the flags tmStop, tmLoop, tmPram, tmBoot. The flags of the *T before this one also stay 1
        LSL.L     D2,D1
        OR.L      D1,D7
        BTST      #tmEcho,D7
        BEQ.S     TestManager.nextTest
        MOVEC     USP,D0
        MOVEQ     #4,D2
        LEA       TestManager.echoFlags(PC),A6
        JMP       TMPutNBytes(PC)
TestManager.echoFlags:
        MOVE.W    D4,D0
        MOVEQ     #2,D2
        LEA       TestManager.nextTest(PC),A6
        JMP       TMPutNBytes(PC)
TestManager.nextTest:
        MOVEQ     #0,D6                         ; no error
        MOVEC     USP,D1
        SWAP      D1                            ; test number
        MOVE.B    #'?',D5                       ; reply if there is no such test. A number of $8000 or more is negative here, and the test does not find it
        CMP.W     NumCritTests(PC),D1
        BGE.S     TestManager.invalid           ; no such test
        ASL.W     #1,D1
        LEA       TJump(PC),A5
        MOVE.W    0(A5,D1.W),D1
        LEA       0(A5,D1.W),A5                 ; A5 = the test
        ; Do one cycle. The USP has the number of cycles in its low word.
        LEA       TestManager.testDone2(PC),A6
        JMP       (A5)
TestManager.testDone2:
        TST.L     D6
        BEQ.S     TestManager.countCycle
        BTST      #tmLoop,D7
        BEQ.S     TestManager.checkStop2
TestManager.forever2:
        LEA       TestManager.forever2(PC),A6   ; do the defective test again and again
        JMP       (A5)
TestManager.checkStop2:
        BTST      #tmStop,D7
        BNE.S     TestManager.testEnd
TestManager.countCycle:
        MOVEC     USP,D1
        SUBQ.W    #1,D1
        MOVEC     D1,USP
        TST.W     D1
        BEQ.S     TestManager.testEnd
        LEA       TestManager.afterCycle(PC),A6
        JMP       TMGetChar(PC)                 ; did the user send a letter?
TestManager.afterCycle:
        TST.W     D5                            ; input from the port stops the test
        BMI.S     TestManager.nextTest
TestManager.testEnd:
        MOVE.L    #$540054,D5                   ; T in the 2 words, for the reply
        BRA.S     TestManager.reply
        ; Not a command: send the letter back.
TestManager.invalid:
        CLR.W     D0
        MOVE.B    D5,D0
        LEA       TestManager.replyDone(PC),A6
        JMP       TMOutChar(PC)
        ; Send the reply: `*`, the command from the high word of D5, CR, LF.
TestManager.reply:
        MOVE.B    #'*',D0
        LEA       TestManager.sendCmd(PC),A6
        JMP       TMOutChar(PC)
TestManager.sendCmd:
        SWAP      D5
        MOVE.B    D5,D0
        SWAP      D5
        LEA       TestManager.sendCrLf(PC),A6
        JMP       TMOutChar(PC)
TestManager.sendCrLf:
        BSET      #tmCrLf,D7
        MOVEQ     #0,D2
        LEA       TestManager.replyDone(PC),A6
        JMP       TMPutNBytes(PC)
TestManager.replyDone:
        BCLR      #tmCrLf,D7
        ; Is there a message to send? With the timer, send it again each second. Without the timer,
        ; send it one time.
TestManager.message:
        BTST      #tmMsgQ,D7
        BEQ.S     TestManager.mainEnd
        BTST      #tmTimer,D7
        BEQ.S     TestManager.send
        MOVE.W    #tmSecond,D0
        LEA       TestManager.timerDone(PC),A6
        JMP       TMCheckTimer(PC)
TestManager.timerDone:
        TST.W     D0
        BPL.S     TestManager.mainEnd           ; the second is not complete
        ; Send the message. The first byte of each text is its length - 1. This part uses A1 and
        ; D4.W. Thus a message after *1 or *B destroys the end address of the RAM test or the byte
        ; count.
TestManager.send:
        LEA       TestManager.headText(PC),A1
        CLR.W     D4
        MOVE.B    (A1)+,D4
TestManager.headLoop:
        MOVE.B    (A1)+,D0
        LEA       TestManager.headNext(PC),A6
        JMP       TMOutChar(PC)
TestManager.headNext:
        DBF       D4,TestManager.headLoop
        BCLR      #tmCrLf,D7
        BSET      #tmAscii,D7                   ; always as digits
        MOVE.L    D6,D0                         ; minor code
        MOVEQ     #4,D2
        LEA       TestManager.major(PC),A6
        JMP       TMPutNBytes(PC)
TestManager.major:
        MOVE.W    D7,D0
        MOVEQ     #2,D2
        LEA       TestManager.tail(PC),A6
        JMP       TMPutNBytes(PC)
TestManager.tail:
        BCLR      #tmAscii,D7                   ; thus a message cancels the command A
        LEA       TestManager.tailText(PC),A1
        CLR.W     D4
        MOVE.B    (A1)+,D4
TestManager.tailLoop:
        MOVE.B    (A1)+,D0
        LEA       TestManager.tailNext(PC),A6
        JMP       TMOutChar(PC)
TestManager.tailNext:
        DBF       D4,TestManager.tailLoop
        BTST      #tmTimer,D7
        BNE.S     TestManager.mainEnd
        BCLR      #tmMsgQ,D7                    ; only one time
TestManager.mainEnd:
        BRA.W     TestManager.main
TestManager.headText:
        DC.B      6,'*APPLE*'                   ; the first byte is the length less 1
TestManager.tailText:
        DC.B      4,'*1*',$D,$A                 ; 1 = this machine. Then CR and LF
TMGetChar:
        ; TMGetChar. Reads a byte from the modem port, if there is one. Out: D5.W = $8000 for no
        ; input. If not, the high byte has the error bits of the SCC, and the low byte is the input.
        ; After a `*`, the input is also in the high word of D5, as the command.
        MOVE.W    #-$8000,D5                    ; no input
        BTST      #tmSccOK,D7
        BEQ.S     TestManager.noInput
        LEA       $50F04000,A2
        BTST      #0,aCtl(A2)                   ; register 0, bit 0: there is input
        BEQ.S     TestManager.noInput
        MOVE.B    #1,D0                         ; select register 1
        LEA       $50F04000,A2
        MOVE.B    D0,aCtl(A2)
        LEA       $50F04000,A2
        MOVE.B    aCtl(A2),D0
        ANDI.B    #$70,D0                       ; parity, overrun and framing errors
        BEQ.S     TestManager.read
        LEA       $50F04000,A2
        MOVE.B    #$30,aCtl(A2)                 ; command: reset the errors
TestManager.read:
        BCLR      #$F,D5                        ; get the byte
        LSL.L     #8,D0
        OR.W      D0,D5
        LEA       $50F04000,A2
        MOVE.B    aData(A2),D5
        BTST      #tmStar,D7
        BEQ.S     TestManager.exit
        MOVE.B    D5,D0
        SWAP      D5                            ; keep the command in the high word
        MOVE.B    D0,D5
        SWAP      D5
TestManager.exit:
        JMP       (A6)
        ; This is a part of code that is not in this ROM: bit 18 selects only 2 NOPs.
TestManager.noInput:
        BTST      #tmNoSleep,D7
        BEQ.S     TestManager.exit2
        NOP
        NOP
TestManager.exit2:
        JMP       (A6)
TMCvtAscii:
        ; TMCvtAscii. Changes the ASCII digit in D0.B to its value in D0.W. An incorrect digit gives
        ; 0, but the codes between `9` and `A` are also accepted.
        ANDI.W    #$7F,D0
        SUBI.B    #'0',D0
        BMI.S     TestManager.error             ; below `0`
        CMPI.B    #$16,D0
        BGT.S     TestManager.error             ; above `F`
        CMPI.B    #9,D0
        BLE.S     TestManager.isDigit
        SUBQ.B    #7,D0                         ; `A`-`F`
TestManager.isDigit:
        JMP       (A6)
TestManager.error:
        CLR.W     D0
        JMP       (A6)
TMGetNBytes:
        ; TMGetNBytes. Reads a number of D2.W bytes from the modem port into D1.L, and waits until
        ; all of them are there. With the flag tmAscii, each byte has 2 digits.
        MOVEA.L   A6,A5                         ; TMGetChar returns through A6
        MOVEQ     #0,D1
        BTST      #tmAscii,D7
        BEQ.S     TestManager.count
        ASL.W     #1,D2                         ; 2 digits for each byte
TestManager.count:
        SUBQ.W    #1,D2
TestManager.wait:
        LEA       TestManager.gotChar(PC),A6
        JMP       TMGetChar(PC)
TestManager.gotChar:
        TST.W     D5
        BMI.S     TestManager.wait              ; no input: wait
        MOVE.B    D5,D0
        BTST      #tmAscii,D7
        BEQ.S     TestManager.byte
        LEA       TestManager.digit(PC),A6
        JMP       TMCvtAscii(PC)                ; to 0-15
TestManager.digit:
        LSL.L     #4,D1
        OR.B      D0,D1
        BRA.S     TestManager.next
TestManager.byte:
        LSL.L     #8,D1
        MOVE.B    D0,D1
TestManager.next:
        DBF       D2,TestManager.wait
        JMP       (A5)
TMPutNBytes:
        ; TMPutNBytes. Sends D2.W bytes of the number in D0 to the modem port, high byte first. Then
        ; it sends CR and LF if the flag tmCrLf is set.
        MOVEA.L   A6,A5
        MOVE.L    D0,D3
        TST.W     D2
        BEQ.S     TestManager.end               ; only CR and LF
        ; Rotate the first byte of the number to the top of D3. The correct count is (4 - D2) * 8,
        ; but the NEG makes it (D2 - 4) * 8. ROL uses only the low 6 bits, and a rotation of 32 bits
        ; has no effect. Thus 4 and 2 bytes are correct (-16 is 48, the same as 16). For 1 or 3
        ; bytes the routine sends incorrect bytes. All callers send 0, 2 or 4 bytes. The 1994 source
        ; has no NEG (USTTestMgr.a:2569-2572).
        MOVE.W    D2,D1
        MOVEQ     #4,D0
        SUB.W     D1,D0
        NEG.W     D0
        MULU.W    #8,D0
        ROL.L     D0,D3
        MOVEQ     #0,D0
        BTST      #tmAscii,D7
        BEQ.S     TestManager.haveDigits
        ASL.W     #1,D2                         ; 2 digits for each byte
TestManager.haveDigits:
        SUBQ.W    #1,D2
TestManager.loop:
        BTST      #tmAscii,D7
        BNE.S     TestManager.toDigit
        ROL.L     #8,D3                         ; next byte
        MOVE.B    D3,D0
        BRA.S     TestManager.sendIt
TestManager.toDigit:
        ROL.L     #4,D3                         ; next 4 bits
        MOVE.B    D3,D0
        ANDI.B    #$F,D0
        CMPI.B    #$A,D0
        BLT.S     TestManager.toAscii
        ADDQ.B    #7,D0                         ; `A`-`F`
TestManager.toAscii:
        ADDI.B    #'0',D0
TestManager.sendIt:
        LEA       TestManager.sent(PC),A6
        JMP       TMOutChar(PC)
TestManager.sent:
        DBF       D2,TestManager.loop
TestManager.end:
        BTST      #tmCrLf,D7
        BEQ.S     TestManager.exit3
        MOVE.B    #$D,D0                        ; CR
        LEA       TestManager.lf(PC),A6
        JMP       TMOutChar(PC)
TestManager.lf:
        MOVE.B    #$A,D0                        ; LF
        LEA       TestManager.exit3(PC),A6
        JMP       TMOutChar(PC)
TestManager.exit3:
        JMP       (A5)
TMOutChar:
        ; TMOutChar. Sends the byte in D0 to the modem port and waits until the SCC completes it.
        LEA       $50F04000,A2
        MOVE.B    #$30,aCtl(A2)                 ; command: reset the errors
        MOVE.B    D0,aData(A2)
TestManager.sending:
        LEA       $50F04000,A2
        MOVE.W    #1,D0
        MOVE.B    D0,aCtl(A2)                   ; select register 1
        LEA       $50F04000,A2
        BTST      #0,aCtl(A2)                   ; bit 0: all bits of the byte are sent
        BEQ.S     TestManager.sending
        JMP       (A6)
TMInitSCC:
        ; TMInitSCC. Prepares channel A of the SCC, the modem port: 8 bits, no parity, 2 stop bits,
        ; 9600 baud, no interrupts. It sets the flag tmSccOK.
        LEA       $50F04000,A0                  ; the SCC. Channel A is at +2
        TST.B     (A0)                          ; after a read, the SCC accepts a register number
        LEA       TestManager.sccTable(PC),A1
TestManager.sccPair:
        MOVE.B    (A1)+,D0
        BMI.S     TestManager.sccEnd
        MOVE.B    D0,aCtl(A0)                   ; the number of the register
        MOVE.B    (A1)+,aCtl(A0)                ; its value
        BRA.S     TestManager.sccPair
TestManager.sccEnd:
        BSET      #tmSccOK,D7
        LEA       $50F04000,A0
        MOVE.B    aData(A0),D0                  ; removes an old byte
        LEA       $50F00000,A1                  ; VIA1
        MOVE.B    #$3D,vDIRA(A1)                ; PA3 is an output
        MOVE.B    vBufA(A1),D0
        BCLR      #vSync,D0                     ; the internal clock for channel A
        MOVE.B    D0,vBufA(A1)
        JMP       (A6)
TestManager.sccTable:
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
TMStartTimer:
        ; TMStartTimer. Starts timer 2 of VIA1 with its largest count, without interrupts. One
        ; period is almost 84 ms.
        LEA       $50F00000,A2                  ; VIA1
        CLR.B     vACR(A2)                      ; timer 2 counts one time
        MOVE.B    #$20,vIER(A2)                 ; no interrupt from timer 2
        MOVE.B    #$FF,vT2C(A2)
        MOVE.B    #$FF,vT2CH(A2)                ; starts the timer
        JMP       (A6)
TMCheckTimer:
        ; TMCheckTimer. Tests if a number of timer periods is complete, and starts the timer again
        ; after each period. In: D0.W = the periods for the next time, less 1, and the high word of
        ; D4 = the counter. Out: bit 15 of D0.W is 1 if the time is complete.
        BCLR      #$F,D0
        LEA       $50F00000,A2                  ; VIA1
        BTST      #5,vIFR(A2)                   ; bit 5: timer 2 is at 0
        BEQ.S     TestManager.running
        MOVE.B    #$20,vIER(A2)
        MOVE.B    #$FF,vT2C(A2)
        MOVE.B    #$FF,vT2CH(A2)                ; start it again
        SWAP      D4                            ; count one period
        SUBQ.W    #1,D4
        BPL.S     TestManager.store             ; more periods
        MOVE.W    D0,D4                         ; start the count again
        BSET      #15,D0                        ; complete
TestManager.store:
        SWAP      D4
TestManager.running:
        JMP       (A6)
TMStoreResults:
        ; TMStoreResults. Writes D7, D6, a mark and a sum into bytes 240 to 251 of the parameter
        ; RAM. The bytes stay there when the power is off. It first removes the write protection of
        ; the clock chip.
        MOVEA.L   A6,A4                         ; return address of this routine
        LEA       StoreResultBytes(PC),A6
        JMP       ClkWpOff(PC)                  ; returns to the next line
StoreResultBytes:
        MOVEQ     #0,D4                         ; D4 = the sum of the bytes
        MOVEQ     #0,D3                         ; D3 = the number of the byte, from 0
        ; Send the 4 bytes of D7, the high byte first.
TestManager.sendD7:
        ROL.L     #8,D7
        MOVE.B    D7,D2                         ; the byte to write
        MOVE.B    D3,D1                         ; its address
        LEA       TestManager.sentD7(PC),A6
        JMP       WrXByte(PC)                   ; also adds the byte to D4
TestManager.sentD7:
        ADDQ.W    #1,D3
        CMPI.W    #4,D3                         ; 4 bytes done?
        BLT.S     TestManager.sendD7
        ; Send the 4 bytes of D6.
TestManager.sendD6:
        ROL.L     #8,D6
        MOVE.B    D6,D2
        MOVE.B    D3,D1
        LEA       TestManager.sentD6(PC),A6
        JMP       WrXByte(PC)
TestManager.sentD6:
        ADDQ.W    #1,D3
        CMPI.W    #8,D3
        BLT.S     TestManager.sendD6
        ; The mark for results of this machine is 'TH' in bytes 248 and 249. Then the sum of the 8
        ; bytes.
        MOVE.L    #$54480000,D5                 ; 'TH' in the high word
        MOVE.W    D4,D5                         ; the sum
TestManager.sendMark:
        ROL.L     #8,D5
        MOVE.B    D5,D2
        MOVE.B    D3,D1
        LEA       TestManager.sentMark(PC),A6
        JMP       WrXByte(PC)
TestManager.sentMark:
        ADDQ.W    #1,D3
        CMPI.W    #$C,D3
        BLT.S     TestManager.sendMark
        JMP       (A4)
ClkSendByte:
        ; ClkSendByte. Sends the byte in D1 to the clock chip, the high bit first. The chip has a
        ; serial line on 3 bits of port B of VIA1: data, clock and enable. The caller must pull the
        ; enable line low first.
        LEA       $50F00000,A0                  ; VIA1
        MOVEQ     #7,D0                         ; 8 bits
        ; D0 has 2 uses. The low word is the counter, and SWAP hides it while the other word holds
        ; the port byte.
TestManager.nextBit:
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
        DBF       D0,TestManager.nextBit
        JMP       (A6)
WrXByte:
        ; WrXByte. Writes the byte in D2 into one of the last 16 bytes of the parameter RAM. D1.B
        ; selects it, 0 to 15. It also adds the byte to the sum in D4.
        MOVEA.L   A6,A5                         ; A6 is necessary for the calls below
        LEA       $50F00000,A0                  ; VIA1
        BCLR      #vRTCEnb,(A0)                 ; enable the clock chip (active low)
        ANDI.W    #$FF,D2
        ADD.W     D2,D4                         ; the sum
        ; Make the extended command. Its bits are 0011 1aaa 0aaa aa00, where the a bits are the
        ; address. $BF40 sets the top 4 address bits, which gives 240 plus D1. Bit 7 of a command
        ; byte is 1 for a read, and the first ANDI.W #$FF7F makes it a write.
        ANDI.W    #$F,D1                        ; keep 0 to 15
        LSL.B     #2,D1                         ; into bits 2 to 5
        ADDI.W    #$BF40,D1
        ROR.W     #8,D1                         ; the first command byte, $BF
        ANDI.W    #$FF7F,D1                     ; $3F: an extended write
        LEA       TestManager.second(PC),A6
        JMP       ClkSendByte(PC)
TestManager.second:
        ROR.W     #8,D1
        ANDI.W    #$FF7F,D1                     ; no effect here: bit 7 is 0
TestManager.firstDone:
        LEA       TestManager.secondDone(PC),A6
        JMP       ClkSendByte(PC)
TestManager.secondDone:
        MOVE.W    D2,D1                         ; the data byte
        LEA       TestManager.done(PC),A6
        JMP       ClkSendByte(PC)
TestManager.done:
        LEA       $50F00000,A0
        BSET      #vRTCEnb,vBufB(A0)            ; disable the clock chip
        JMP       (A5)

ClkWpOff:
        ; ClkWpOff. Removes the write protection of the clock chip: it writes $55 to the register of
        ; the command $35.
        MOVEA.L   A6,A5
        MOVEQ     #$35,D1                       ; the command
        MOVEQ     #$55,D2                       ; the value: bit 7 = 0 permits the writes
        LEA       $50F00000,A0                  ; VIA1
        BCLR      #vRTCEnb,vBufB(A0)            ; enable the clock chip (active low)
        LEA       TestManager.cmdSent(PC),A6
        JMP       ClkSendByte(PC)
TestManager.cmdSent:
        MOVE.W    D2,D1
        LEA       TestManager.valueSent(PC),A6
        JMP       ClkSendByte(PC)
TestManager.valueSent:
        LEA       $50F00000,A0
        BSET      #vRTCEnb,vBufB(A0)
        JMP       (A5)
FindRAMSize:
        ; FindRAMSize, test 0 of the Test Manager. It finds the size of the RAM chips in bank A and
        ; tells the GLUE chip, which then knows where bank B starts. Then it finds the size of all
        ; RAM. Out: D6.L = the size in bytes.
        ; Step 1: bank A. Start with the largest chips. Tell the GLUE chip this size and look for
        ;         RAM in the upper half of the bank. If there is RAM, the size is correct. If not,
        ;         try the next size.
        LEA       TestManager.chipSizes(PC),A0          ; the 4 sizes
        LEA       TestManager.chipImage(PC),A3
        MOVEA.L   (A3),A4                       ; A4 = 0: an image of the RAM shows there
TestManager.nextChips:
        MOVEQ     #0,D0                         ; D0 = the address of the upper half, in MB
        MOVE.B    (A0)+,D0
        LEA       $50F02000,A2                  ; VIA2
        ORI.B     #$C0,vDIRA(A2)                ; PA6 and PA7 are outputs
        MOVE.B    vBufA(A2),D2
        ANDI.B    #$3F,D2
        OR.B      (A0)+,D2                      ; the bits for this size
        MOVE.B    D2,vBufA(A2)
        CMPI.B    #$FF,(A0)
        BEQ.S     SizeMem                       ; the smallest size: no test
        MOVEQ     #0,D6
        LEA       TestManager.probedA(PC),A5
        JMP       ProbeRAM(PC)
TestManager.probedA:
        TST.L     D6
        BEQ.S     TestManager.nextChips                 ; no RAM there: smaller chips
SizeMem:
        ; Step 2: the size of all RAM. SizeMem looks for RAM at each address where the RAM can end.
        ;         The first address without RAM is the size.
        LEA       TestManager.ramEnds(PC),A0
        LEA       TestManager.endImages(PC),A3
TestManager.nextSize:
        MOVEQ     #0,D0
        MOVE.B    (A0)+,D0                      ; the address in MB
        MOVEA.L   (A3)+,A4                      ; the address where an image can show
        CMPI.B    #$FF,(A0)
        BNE.S     TestManager.probe                     ; not the last row
        ; The last row: all 128 MB are there. The size is the largest one, and no probe is
        ; necessary.
        LSL.L     #8,D0
        LSL.L     #8,D0
        LSL.L     #4,D0                         ; MB to bytes
        MOVE.L    D0,D6
        BRA.S     TestManager.doneb
TestManager.probe:
        MOVEQ     #0,D6                         ; ProbeRAM changes D6 only if it finds RAM
        LEA       TestManager.probed(PC),A5
        JMP       ProbeRAM(PC)
TestManager.probed:
        TST.L     D6
        BNE.S     TestManager.nextSize                  ; there is RAM: try the next size
        MOVE.L    A1,D6                         ; no RAM: this address is the size
TestManager.doneb:
        JMP       (A6)
ProbeRAM:
        ; ProbeRAM. Looks for RAM at the address D0.B * 1 MB. It writes 8 patterns there
        ; and reads them back. If the pattern also shows at the address in A4, the RAM is only an
        ; image of other RAM.
        ; One good byte of the 4 is sufficient, thus one bad chip does not hide the RAM. Out: D6.L =
        ; the address if there is RAM. If not, D6 does not change. A1 = the address. It returns
        ; through A5.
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
        LSL.L     #4,D0                         ; MB to bytes
        MOVEA.L   D0,A1
        MOVEQ     #7,D0                         ; 8 patterns
        CLR.L     (A4)                          ; the image address starts at zero
TestManager.nextPattern:
        MOVE.L    D2,(A1)                       ; write the pattern
        TST.L     (A4)                          ; does it show at the lower address too?
        BNE.S     TestManager.noRAM                     ; yes: only an image, no RAM
        ; Write ones to a different address. If there is no RAM, the lines of the data bus can keep
        ; the last value for a short time. The source of 1994 writes ones for the same cause
        ; (SizeMem.a:216-218, 1063). Here the TST also reads zeros after the pattern.
        MOVE.L    D3,$0004
        MOVE.L    D3,$0004
        MOVE.L    (A1),D1                       ; read the pattern back
        ; Compare the 4 bytes, one at a time. D2 has 4 equal bytes, thus its rotations have no
        ; effect.
        CMP.B     D1,D2
        BEQ.S     TestManager.good
        ROR.L     #8,D1
        ROR.L     #8,D2
        CMP.B     D1,D2
        BEQ.S     TestManager.good
        ROR.L     #8,D1
        ROR.L     #8,D2
        CMP.B     D1,D2
        BEQ.S     TestManager.good
        ROR.L     #8,D1
        ROR.L     #8,D2
        CMP.B     D1,D2
        BNE.S     TestManager.noRAM                     ; all 4 bytes are bad: no RAM
TestManager.good:
        ROL.L     #1,D2                         ; the next pattern: each bit moves one position
        DBF       D0,TestManager.nextPattern
        MOVE.L    A1,D6                         ; 8 good patterns: there is RAM
TestManager.noRAM:
        JMP       (A5)
        ; The sizes of bank A: the middle of the bank in MB, and bits 6 and 7 of port A of VIA2.
TestManager.chipSizes:
        DC.B      32,$C0                        ; chips of 16 Mbit: 64 MB
        DC.B      8,$80                         ; chips of 4 Mbit: 16 MB
        DC.B      2,$40                         ; chips of 1 Mbit: 4 MB
        DC.B      1,$00                         ; chips of 256 Kbit: 1 MB. There is no test for this row
        DC.B      -1,-1                         ; the end
        ; All possible sizes of the RAM in MB. The sums are bank A + bank B.
TestManager.ramEnds:
        DC.B      1,2,4,5                       ; 1, 1 + 1, 4, 4 + 1
        DC.B      8,16,17,20                    ; 4 + 4, 16, 16 + 1, 16 + 4
        DC.B      32,64,65,68                   ; 16 + 16, 64, 64 + 1, 64 + 4
        DC.B      80,128                        ; 64 + 16, 64 + 64
        DC.B      -1,-1                         ; the end
TestManager.chipImage:
        DC.L      0                             ; the image for step 1
        ; For each size in .ramEnds: the address where an image of the RAM can show. If bank B is
        ; smaller than bank A, this is the start of bank B.
TestManager.endImages:
        DC.L      0,0,0,$400000                 ; 1, 2, 4 and 5 MB
        DC.L      0,0,$1000000,$1000000         ; 8, 16, 17 and 20 MB
        DC.L      0,0,$4000000,$4000000         ; 32, 64, 65 and 68 MB
        DC.L      $4000000,0                    ; 80 and 128 MB
BankASizes:
        ; The size of bank A in bytes, for bits 6 and 7 of port A of VIA2. Bank B starts there.
        DC.L      $100000                       ; 0: 1 MB
        DC.L      $400000                       ; 1: 4 MB
        DC.L      $1000000                      ; 2: 16 MB
        DC.L      $4000000                      ; 3: 64 MB
DataBusTest:
        ; DataBusTest, test 1. Tests the lines of the data bus with the 8 bytes at A0. The routine
        ; writes a long with one 1 bit and a long with one 0 bit. Then it reads them. The 2 bits
        ; move through all 32 positions, 8 times.
        ; Out: D6.L = a bit mask of the bad data lines, 0 to 31. Zero if all are good. Apple:
        ;      STCritTests.a:131-160.
        MOVEQ     #1,D0                         ; one 1 bit
        MOVEQ     #-2,D1
        MOVE.W    #$FF,D2                       ; 256 times
TestManager.nextBitb:
        MOVEM.L   D0-D1,(A0)
        ; The EOR reads the long and keeps only the bad bits in RAM. The OR reads them again and
        ; collects them.
        EOR.L     D0,(A0)
        OR.L      (A0),D6
        EOR.L     D1,4(A0)                      ; the same for the other long
        OR.L      4(A0),D6
        ROL.L     #1,D0                         ; move the 1 bit
        ROL.L     #1,D1                         ; move the 0 bit
        DBF       D2,TestManager.nextBitb
        JMP       (A6)
StartUpROMTest:
        ; StartUpROMTest. Tests the ROM at the start. It adds all words of the ROM after the first
        ; long. The sum must be equal to that first long. Out: D6.W = $FFFF if the sum is incorrect.
        ; Apple: STCritTests.a:172-199.
        MOVEQ     #0,D0                         ; the high word stays 0: each word is an unsigned number
        MOVEQ     #0,D1                         ; the sum
        LEA       MYFIRSTPROC.L,A0
        MOVE.L    (A0)+,D4                      ; the correct sum
        MOVE.L    #$1FFFE,D3                    ; 131070 words: 256 KB less the first long
TestManager.nextWord:
        MOVE.W    (A0)+,D0
        ADD.L     D0,D1
        SUBQ.L    #1,D3
        BNE.S     TestManager.nextWord
        ; Apple's source keeps these 2 NOPs for use with an emulator.
        NOP
        NOP
        EOR.L     D4,D1                         ; is the sum good?
CKSUMBR:
        BEQ.S     TestManager.romGood
        MOVE.W    #-1,D6
TestManager.romGood:
        JMP       (A6)
Mod3Test:
        ; Mod3Test, test 2. Tests all RAM from A0 to A1 fast. Each long of the RAM goes through 3
        ; patterns, and each bit is 1 in 2 of them and 0 in one. The routine does not look at each
        ; long. It makes each long from the long before it, thus an error moves to the end. Then it
        ; looks only at the last 3 longs.
        ; The minimum length is 3 longs. Out: D6.L = a bit mask of the bad data lines. Zero if the
        ; RAM is good. A0 and A1 do not change. Apple: STCritTests.a:202-421.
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
        BNE.S     TestManager.countb
        SUBQ.W    #1,D3
TestManager.countb:
        SUBQ.W    #1,D5
        MOVEQ     #$C,D4                        ; bytes in a block
        ; Step 2. Fill the RAM. Call the 3 patterns P0, P1 and P2. The exclusive OR of 2 of them is
        ; always the third.
        MOVEM.L   TestManager.patterns(PC),D0-D2
TestManager.fill:
        MOVEM.L   D0-D2,(A2)
        ADDA.L    D4,A2
        DBF       D5,TestManager.fill
        DBF       D3,TestManager.fill
        ; Fill the last 0, 1 or 2 longs. D4 becomes the position in the table of the 3 longs that
        ; must be at the end after step 4.
        MOVEQ     #4,D4                         ; no long stays: the end is P1, P2, P0
        CMPA.L    A2,A1
        BEQ.S     TestManager.filled
        MOVE.L    D0,(A2)+                      ; the first long
        MOVEQ     #8,D4                         ; one long: the end is P2, P0, P1
        CMPA.L    A2,A1
        BEQ.S     TestManager.filled
        MOVE.L    D1,(A2)+                      ; the second long
        MOVEQ     #0,D4                         ; 2 longs: the end is P0, P1, P2
        ; Step 3. Change each long to the next pattern. P0, P1, P2 becomes P2, P0, P1. Each long
        ; gets the exclusive OR with the new value of the long below it. A bad bit thus goes into
        ; all longs above it.
TestManager.filled:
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
TestManager.shift1:
        MOVE.L    (A2)+,D2
        EOR.L     D2,(A2)
        SUBQ.L    #1,D3
        BNE.S     TestManager.shift1
        ; Step 4. The same again. P2, P0, P1 becomes P1, P2, P0.
        MOVEA.L   A0,A2
        EOR.L     D0,(A2)                       ; P2 becomes P1
        ADDI.L    #-1,D2
TestManager.shift2:
        MOVE.L    (A2)+,D2
        EOR.L     D2,(A2)
        SUBQ.L    #1,D5
        BNE.S     TestManager.shift2
        ; Step 5. Compare the last 3 longs. An error from step 3 shows only in each second long
        ; after step 4. Thus one long is not sufficient.
        MOVEM.L   -$C(A1),D0-D2                 ; the last 3 longs
        LEA       TestManager.patterns(PC),A4
        MOVEM.L   0(A4,D4.W),D3-D5              ; the correct values
        EOR.L     D3,D0                         ; keep only the bad bits
        EOR.L     D4,D1
        EOR.L     D5,D2
        OR.L      D2,D0                         ; collect them
        OR.L      D1,D0
        OR.L      D0,D6
        JMP       (A6)
TestManager.patterns:
        DC.L      $6DB6DB6D,$B6DB6DB6,$DB6DB6DB ; P0, P1, P2: the bits 011 again and again
        DC.L      $6DB6DB6D                     ; P0 again, because the 3 longs can start at P1 or P2
        DC.L      $B6DB6DB6                     ; P1 again
RevMod3Test:
        ; RevMod3Test, test 5. The same test as Mod3Test, but from the top down. An error moves to
        ; the start of the RAM, and the routine looks at the first 3 longs. The start code does not
        ; use it. Apple: STCritTests.a:423-642.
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
        BNE.S     TestManager.revCount                  ; 0: borrow from the high word
        SUBQ.W    #1,D3
TestManager.revCount:
        SUBQ.W    #1,D5
        MOVEQ     #$C,D4                        ; no use here: -(A3) does the step
        ; Step 2. Fill the RAM from the top down with the 3 patterns P0, P1 and P2.
        MOVEM.L   TestManager.revPatterns(PC),D0-D2
TestManager.revFill:
        MOVEM.L   D0-D2,-(A3)
        DBF       D5,TestManager.revFill
        DBF       D3,TestManager.revFill
        ; Fill the first 0, 1 or 2 longs. D4 becomes the position in the table of the 3 longs that
        ; must be at the start after step 4.
        MOVEQ     #8,D4                         ; no long stays: the start is P2, P0, P1
        CMPA.L    A3,A0
        BEQ.S     TestManager.revFilled
        MOVE.L    D2,-(A3)
        MOVEQ     #4,D4                         ; one long: the start is P1, P2, P0
        CMPA.L    A3,A0
        BEQ.S     TestManager.revFilled
        MOVE.L    D1,-(A3)
        MOVEQ     #0,D4                         ; 2 longs: the start is P0, P1, P2
        ; Step 3. Each long gets the exclusive OR with the new value of the long above it. A bad bit
        ; goes into all longs below it.
TestManager.revFilled:
        MOVEA.L   A1,A3
        SUBQ.L    #4,A3                         ; the last long
        MOVE.L    A3,D3
        SUB.L     A0,D3
        LSR.L     #2,D3
        MOVE.L    D3,D5                         ; the number of longs less 1, also for step 4
        EOR.L     D1,(A3)                       ; P2 becomes P0
        ADDI.L    #-1,D0                        ; D0 has no use here: the operand puts ones on the data bus
TestManager.revShift1:
        MOVE.L    (A3),D0
        EOR.L     D0,-(A3)
        SUBQ.L    #1,D3
        BNE.S     TestManager.revShift1
        ; Step 4. The same again.
        MOVEA.L   A1,A3
        SUBQ.L    #4,A3
        EOR.L     D2,(A3)                       ; P0 becomes P1
        ADDI.L    #-1,D0
TestManager.revShift2:
        MOVE.L    (A3),D0
        EOR.L     D0,-(A3)
        SUBQ.L    #1,D5
        BNE.S     TestManager.revShift2
        ; Step 5. Compare the first 3 longs.
        MOVEM.L   (A0),D0-D2
        LEA       TestManager.revPatterns(PC),A4
        MOVEM.L   0(A4,D4.W),D3-D5              ; the correct values
        EOR.L     D3,D0                         ; keep only the bad bits
        EOR.L     D4,D1
        EOR.L     D5,D2
        OR.L      D2,D0                         ; collect them
        OR.L      D1,D0
        OR.L      D0,D6
        JMP       (A6)
TestManager.revPatterns:
        DC.L      $6DB6DB6D,$B6DB6DB6,$DB6DB6DB ; P0, P1, P2
        DC.L      $6DB6DB6D                     ; P0 again
        DC.L      $B6DB6DB6                     ; P1 again
RomTest:
        ; RomTest, test 4. Tests each of the 4 ROM chips separately. Each chip has one byte of each
        ; long. The table ROMByteSums has the correct sums. The start code does not use this test.
        ; Out: bits 0 to 3 of D6.L = a chip is bad. Bit 0 is for the chip with the bytes at address
        ;      0, 4, 8 and so on. Apple: STCritTests.a:663-767.
        LEA       ROMByteSums.L,A1              ; A1 = the table with the 4 correct sums
        LEA       MYFIRSTPROC.L,A0
        MOVE.L    (A0)+,D0                      ; do not count the first long, the checksum
        MOVEA.L   A1,A2
        ; D0 to D3 = the sums of the bytes 0 to 3 of each long. D4 = one byte, with the other bits
        ; 0.
        MOVEQ     #0,D0
        MOVEQ     #0,D1
        MOVEQ     #0,D2
        MOVEQ     #0,D3
        MOVEQ     #0,D4
        MOVEQ     #0,D5
TestManager.before:
        MOVE.L    (A0)+,D5                      ; from the start to the table
        MOVE.B    D5,D4
        ADD.L     D4,D3
        LSR.L     #8,D5
        MOVE.B    D5,D4
        ADD.L     D4,D2
        LSR.L     #8,D5
        MOVE.B    D5,D4
        ADD.L     D4,D1
        LSR.L     #8,D5
        MOVE.B    D5,D4
        ADD.L     D4,D0
        CMPA.L    A0,A1
        BGT.S     TestManager.before
        ADDA.W    #$10,A0                       ; do not count the table
        LEA       $40840000,A1                  ; the end of the ROM
TestManager.after:
        MOVE.L    (A0)+,D5                      ; from the table to the end
        MOVE.B    D5,D4
        ADD.L     D4,D3
        LSR.L     #8,D5
        MOVE.B    D5,D4
        ADD.L     D4,D2
        LSR.L     #8,D5
        MOVE.B    D5,D4
        ADD.L     D4,D1
        LSR.L     #8,D5
        MOVE.B    D5,D4
        ADD.L     D4,D0
        CMPA.L    A0,A1
        BGT.S     TestManager.after
        ; Compare with the 4 sums.
        MOVE.L    (A2)+,D4
        EOR.L     D4,D0
        BEQ.S     TestManager.secondb
        BSET      #0,D6
TestManager.secondb:
        MOVE.L    (A2)+,D4                      ; chip 1
        EOR.L     D4,D1
        BEQ.S     TestManager.third
        BSET      #1,D6
TestManager.third:
        MOVE.L    (A2)+,D4                      ; chip 2
        EOR.L     D4,D2
        BEQ.S     TestManager.fourth
        BSET      #2,D6
TestManager.fourth:
        MOVE.L    (A2)+,D4                      ; chip 3
        EOR.L     D4,D3
        BEQ.S     TestManager.romDone2
        BSET      #3,D6
TestManager.romDone2:
        JMP       (A6)
ExtRAMTest:
        ; ExtRAMTest, test 6. Tests the RAM from A0 to A1 fully. It looks at each long before each
        ; change, first from the bottom up and then from the top down. If the change of one long
        ; also changes a different long, the next look finds that. The start code does not use it.
        ; Out: D6.L = a bit mask of the bad data lines. It does not change if the RAM is good.
        ;      Apple: STCritTests.a:769-890.
        MOVEQ     #0,D0
        MOVEQ     #-1,D1                        ; for the exclusive OR: change all bits
        MOVEA.L   A0,A2
        MOVE.L    A1,D2
        SUB.L     A0,D2
        LSR.L     #2,D2                         ; the number of longs
        MOVE.L    D2,D3                         ; a copy for each step
        ; Step 1, up: write zeros.
TestManager.clear:
        MOVE.L    D0,(A2)+
        SUBQ.L    #1,D2
        BNE.S     TestManager.clear
        ; Step 2, up: each long must be all zeros. Change it to all ones.
        MOVE.L    D3,D2
        MOVEA.L   A0,A2
TestManager.up1:
        TST.L     (A2)
        BNE.S     TestManager.bad
        EOR.L     D1,(A2)+
        SUBQ.L    #1,D2
        BNE.S     TestManager.up1
        ; Step 3, down: change each long back to zeros. The result is not zero if the long was not
        ; all ones.
        MOVE.L    D3,D2
TestManager.down1:
        EOR.L     D1,-(A2)
        BNE.S     TestManager.bad
        SUBQ.L    #1,D2
        BNE.S     TestManager.down1
        ; Step 4, up: the same as step 2.
        MOVE.L    D3,D2
TestManager.up2:
        TST.L     (A2)
        BNE.S     TestManager.bad
        EOR.L     D1,(A2)+
        SUBQ.L    #1,D2
        BNE.S     TestManager.up2
        ; Step 5, down: the same as step 3.
        MOVE.L    D3,D2
TestManager.down2:
        EOR.L     D1,-(A2)
        BNE.S     TestManager.bad
        SUBQ.L    #1,D2
        BNE.S     TestManager.down2
        ; Step 6, up: only look for zeros.
        MOVE.L    D3,D2
TestManager.last:
        TST.L     (A2)+
        BNE.S     TestManager.bad
        SUBQ.L    #1,D2
        BNE.S     TestManager.last
        JMP       (A6)                          ; all RAM is good
        ; A2 is the address of the bad long. But after step 6, A2 is one long too high, and D6 gets
        ; the bits of the incorrect long. If that long is zero, D6 reports no error. This is an
        ; error in the code.
TestManager.bad:
        OR.L      (A2),D6
        JMP       (A6)
AddrLineTest:
        ; AddrLineTest, test 3. Tests the address lines, and the place of the images of the RAM. In:
        ; A0 = the size of the RAM. Out: D6.L = 0 if all lines are good. If not, the bits that are
        ; different, or the size of the RAM for an error in step 1.
        ; Step 1: an address above the RAM is an image of an address in the RAM. The table gives
        ;         this address for each size of the RAM. Write above the RAM, and look for the
        ;         change there.
        CLR.W     D0
        LEA       $50F02000,A2                  ; VIA2
        MOVE.B    vBufA(A2),D0                  ; the size of the chips in bank A
        ANDI.B    #$C0,D0
        LSR.B     #4,D0                         ; 4 bytes for each size
        LEA       BankASizes(PC),A2
        MOVEA.L   0(A2,D0.W),A2                 ; A2 = the size of bank A
        LEA       TestManager.imageTable(PC),A1
TestManager.findSize:
        CMPA.L    (A1)+,A0
        BEQ.S     TestManager.haveRow                   ; this row is for the size in A0
        TST.L     (A1)+                         ; go to the next row
        CMPI.L    #$8070605,(A1)                ; the end of the table?
        BNE.S     TestManager.findSize
        MOVE.L    A0,D0                         ; not a possible size: the error is the size
        BRA.W     TestManager.addrDone
TestManager.haveRow:
        TST.L     (A1)
        BMI.S     TestManager.noImage                   ; there must be no image at 0
        MOVEA.L   (A1),A1
        CLR.L     (A1)
        MOVE.L    #-$5A4B3C2E,(A0)              ; the pattern $A5B4C3D2, directly above the RAM
        TST.L     (A1)
        BNE.S     TestManager.step2                     ; the image shows: good
        MOVE.L    A0,D0                         ; no image: the error is the size
        BRA.S     TestManager.addrDone
TestManager.noImage:
        CLR.L     $0000
        MOVE.L    #-$5A4B3C2E,(A0)
        TST.L     $0000
        BEQ.S     TestManager.step2                     ; address 0 did not change: good
        MOVE.L    A0,D0
        BRA.S     TestManager.addrDone
        ; A2 = the highest address to test, a power of 2. It is the start of bank B, or the middle
        ; of bank A if there is no bank B.
TestManager.step2:
        CMPA.L    A2,A0
        BGT.S     TestManager.haveTop
        MOVE.L    A2,D0
        LSR.L     #1,D0
        MOVEA.L   D0,A2
TestManager.haveTop:
        CLR.L     $0000
        ; Step 2, up: write each power of 2 as a long at the address with the same number: 4 at $4,
        ; 8 at $8 and so on. If a line is bad, 2 of these addresses are the same place in RAM.
        MOVEQ     #4,D5
TestManager.writeUp:
        MOVEA.L   D5,A3
        MOVE.L    D5,(A3)
        LSL.L     #1,D5
        CMP.L     A2,D5
        BLE.S     TestManager.writeUp
        SUBA.L    A3,A3
        MOVE.L    (A3),D0
        BNE.S     TestManager.addrDone                  ; address 0 is not 0: a line above it is always 0
        MOVEQ     #4,D5
TestManager.readUp:
        MOVEA.L   D5,A3
        MOVE.L    (A3),D0
        EOR.L     D5,D0
        BNE.S     TestManager.addrDone                  ; the bits that are different
        LSL.L     #1,D5
        CMP.L     A2,D5
        BLE.S     TestManager.readUp
        ; Step 3, down: the same writes in the other order. Then an error shows at the other one of
        ; the 2 addresses.
        MOVE.L    A2,D5
        LSL.L     #1,D5
TestManager.writeDown:
        LSR.L     #1,D5
        CMPI.L    #4,D5
        BLT.S     TestManager.checkDown
        MOVEA.L   D5,A3
        MOVE.L    D5,(A3)
        BRA.S     TestManager.writeDown
TestManager.checkDown:
        SUBA.L    A3,A3
        MOVE.L    (A3),D0
        BNE.S     TestManager.addrDone
        MOVEQ     #4,D5
TestManager.readDown:
        MOVEA.L   D5,A3
        MOVE.L    (A3),D0
        EOR.L     D5,D0
        BNE.S     TestManager.addrDone
        LSL.L     #1,D5
        CMP.L     A2,D5
        BLE.S     TestManager.readDown
        MOVEQ     #0,D0                         ; good
TestManager.addrDone:
        MOVE.L    D0,D6
        JMP       (A6)
        ; The size of the RAM, and the address where the first address above the RAM shows. -1 = it
        ; does not show at address 0.
TestManager.imageTable:
        DC.L      $100000,-1                    ; 1 MB: only bank A
        DC.L      $200000,0                     ; 2 MB: 1 + 1
        DC.L      $400000,-1                    ; 4 MB: only bank A
        DC.L      $500000,$400000               ; 5 MB: 4 + 1. The image is in bank B
        DC.L      $800000,0                     ; 8 MB: 4 + 4
        DC.L      $1000000,-1                   ; 16 MB: only bank A
        DC.L      $1100000,$1000000             ; 17 MB: 16 + 1
        DC.L      $1400000,$1000000             ; 20 MB: 16 + 4
        DC.L      $2000000,0                    ; 32 MB: 16 + 16
        DC.L      $4000000,0                    ; 64 MB: only bank A. The other rows of this type have -1
        DC.L      $4100000,$4000000             ; 65 MB: 64 + 1
        DC.L      $4400000,$4000000             ; 68 MB: 64 + 4
        DC.L      $5000000,$4000000             ; 80 MB: 64 + 16
        DC.L      $8000000,0                    ; 128 MB: 64 + 64
        DC.L      $08070605                     ; the end
NoTest:                                         ; Test 7 of the Test Manager: no test, always good.
        MOVEQ     #0,D6                         ; no error
        JMP       (A6)
NumCritTests:
        ; In Apple's source this is MaxTest (USTTestMgr.a:1028).
        DC.W      8                             ; the number of tests in TJump
TJump:
        DC.W      FindRAMSize-TJump             ; test 0: the size of the RAM
        DC.W      DataBusTest-TJump             ; test 1: data lines
        DC.W      Mod3Test-TJump                ; test 2: fast RAM test, from the bottom up
        DC.W      AddrLineTest-TJump            ; test 3: address lines
        DC.W      RomTest-TJump                 ; test 4: each ROM chip
        DC.W      RevMod3Test-TJump             ; test 5: fast RAM test, from the top down
        DC.W      ExtRAMTest-TJump              ; test 6: full RAM test
        DC.W      NoTest-TJump                  ; test 7: no test
