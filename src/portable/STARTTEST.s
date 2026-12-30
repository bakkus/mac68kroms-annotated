; STARTTEST.s
; The exception vectors of the tests, and StartTest1, which does the power-on tests
; (OS/StartMgr/USTStartUp.a)
; $0009BA-$000E88
;
; This introduction is about the 3 files from STARTTEST.s to TMPROC.s.
;
; StartTest1 is the first large step after a reset. It switches the chips on, tests them, finds the
; size of the RAM, and goes to StartInit1. TMPROC.s is the Test Manager. A test computer or a
; program can test the chips, the RAM and the ROM with it. Most of the tests are in CRITPROC.s and
; NONCRITPROC.s.
;
; THE ORDER. The code is the number of the error in the low byte of D7.
;
;     test ROM at $F80000     if it is there, it gets control.
;     VIA                     code 6.
;     test jumper             bit 2 of port B is 0: a test computer gets control after the tests.
;     power of the chips      code $14.
;     ROM checksum            code 1.
;     power chip              code $10, its own self-test.
;     screen memory           codes $83 (addresses) and $82 (data).
;     SCSI chip, SWIM         codes $B and $C.
;     data bus                code $E, with the RAM at address 0.
;     size of the RAM         code $11, with a test of the first $400 bytes.
;     startup sound
;     SCC                     codes $84 (registers), $86 (timers) and $85 (data).
;     VIA                     code $87.
;     sound chip              code $89.
;     data bus                code 8, with the last 8 bytes below the RAM disk.
;     address lines           code 5.
;     RAM                     code 3.
;
; The last line is RamTest. StartInit1 calls it at a cold start for the RAM below the RAM disk. The
; tests with code 6, $B and $C only read or write the chip, and look for an exception.
;
; CRITICAL OR NOT. The tests between the sound and the code 8 are not critical. After an error in
; one of them, NCERRORHANDLER writes D6 and D7 into the last 8 bytes of the parameter RAM, and the
; start continues. An error of the other tests stops the start.
;
; REGISTERS. The RAM can be defective. Thus the code keeps its data in registers, and most of it
; uses no stack. A test returns with JMP (A6).
;
;     D7     low word: the major code. High word: the flags, tmMsgQ to tmBoot.
;     D6     the minor code: 0 = good, or usually a mask of the bad lines or the number of a step.
;     A0, A1 start and end of the RAM to test.
;     USP    keeps a register for a time, because the code does not use the user stack.
;
; HOW A RESULT GETS OUT. ERROR2HANDLER plays a sound and goes to CritErr, which shows
; D7 and D6 with the Sad Mac. ERROR3HANDLER does the same for RamTest, with a different sound. Then
; TMRestart starts, with 0 in D6 and D7. With the jumper there is no Sad Mac. The Test Manager then
; sends the 2 codes about each second, also if all tests are good.
;
; THE POWER CHIP. The self-test cannot use _PMgrOp, because this trap needs RAM. QUASIPWRMGR does
; the same transfer with registers only. Its data and its reply have not more than 4 bytes, in D1
; from the left end. RDXBYTE and WrXByte use it for one byte of the parameter RAM.
;
; THE TEST MANAGER has 2 entries. The table TJump has the critical tests, numbers 0 to 7. The table
; NJUMP has the others, numbers $80 to $8A.
;
;     TMRestart     It gets commands from the modem port at 9600 baud. *R sends the 2 codes, *T and
;                   *N do a test, *G calls a program, *P sends a command to the power chip. After
;                   a time without a charger, it puts the machine to sleep. The test jumper and *7
;                   prevent this.
;     TestManager        The trap _TestManager ($A06B), for a program. Command 7 tests the RAM from
;                   address 0 in blocks of 64 KB. With the flag tmPram it writes the errors to the
;                   parameter RAM. Then it starts the machine again.
;
; THE VECTORS OF THE SELF-TEST. STARTTEST is a table of 64 exception vectors. StartTest1 copies it
; to address 0 before the first test. The tests of the RAM write there too, thus it copies the table
; again after the last test. Later SysErrInit writes the vectors of the system.
;
; Each exception has a small routine, BusError to PMMUAccess. It puts a number for the
; exception into the high byte of D7.W. The low byte has the code of the test. For example, $0206 is
; an address error in the test of the VIA. All of them end in ExceptionHandler. It sets the flag
; tmExcp, puts the address of the exception frame into D6, and goes to ERROR2HANDLER. The table also
; has vectors for a coprocessor and an MMU, which this machine does not have.
;
; FAULTS. StartTest1 has a fault.

STARTTEST:
        ; The exception vectors for the self-test. StartTest1 copies them to address 0 before its
        ; first test, and again after its last one. Then SysErrInit writes other vectors.
        DC.L      $00002000                     ; 0: stack pointer. The table is only a copy, and no reset reads it
        DC.L      StartTest1                    ; 1: PC. This too is only for the copy
        DC.L      BusError                      ; 2: bus error
        DC.L      AdrError                      ; 3: address error
        DC.L      illError                      ; 4: illegal instruction
        DC.L      ZerError                      ; 5: division by zero
        DC.L      ChkError                      ; 6: CHK
        DC.L      xTrapx                        ; 7: TRAPV
        DC.L      PrivError                     ; 8: privilege violation
        DC.L      Trace                         ; 9: trace
        DC.L      LineA                         ; 10: A-line instruction
        DC.L      LineF                         ; 11: F-line instruction
        DC.L      NotAss                        ; 12: not in use
        DC.L      cpProtocol                    ; 13: coprocessor protocol violation
        DC.L      FormatX                       ; 14: format error
        DC.L      SpurInterrupt                 ; 15: interrupt from a chip without a vector
        DC.L      NotAss                        ; 16: not in use, the same to 23
        DC.L      NotAss
        DC.L      NotAss
        DC.L      NotAss
        DC.L      NotAss
        DC.L      NotAss
        DC.L      NotAss
        DC.L      NotAss
        DC.L      SpurInterrupt                 ; 24: spurious interrupt
        DC.L      IntLevel1                     ; 25: level 1, the VIA
        DC.L      IntLevel2                     ; 26: level 2, the SCC and the sound chip
        DC.L      IntLevel3                     ; 27: level 3
        DC.L      IntLevel4                     ; 28: level 4, the programmer's switch
        DC.L      IntLevel5                     ; 29: level 5
        DC.L      IntLevel6                     ; 30: level 6
        DC.L      IntLevel7                     ; 31: level 7
        DC.L      TstTrapN                      ; 32: TRAP #0, the same to TRAP #15 at 47
        DC.L      TstTrapN
        DC.L      TstTrapN
        DC.L      TstTrapN
        DC.L      TstTrapN
        DC.L      TstTrapN
        DC.L      TstTrapN
        DC.L      TstTrapN
        DC.L      TstTrapN
        DC.L      TstTrapN
        DC.L      TstTrapN
        DC.L      TstTrapN
        DC.L      TstTrapN
        DC.L      TstTrapN
        DC.L      TstTrapN
        DC.L      TstTrapN
        DC.L      TstFpBranch                   ; 48: 68881, branch on an unordered condition
        DC.L      TstFpInexact                  ; 49: 68881, inexact result
        DC.L      TstFpZeroDiv                  ; 50: 68881, division by zero
        DC.L      TstFpUnderflow                ; 51: 68881, underflow
        DC.L      TstFpOperand                  ; 52: 68881, operand error
        DC.L      TstFpOverflow                 ; 53: 68881, overflow
        DC.L      TstFpNaN                      ; 54: 68881, signaling NaN
        DC.L      NotAss                        ; 55: not in use
        DC.L      PMMUConfig                    ; 56: 68851, configuration error
        DC.L      PMMUillegal                   ; 57: 68851, illegal operation
        DC.L      PMMUAccess                    ; 58: 68851, access level violation
        DC.L      NotAss                        ; 59: not in use, the same to 63
        DC.L      NotAss
        DC.L      NotAss
        DC.L      NotAss
        DC.L      NotAss

;---------------------------------------------------------------------------------------------------
; BusError                                                                                  $000ABA
;
; The routine for a bus error, in the tests. If the flag tmBusErrOK is 1, it continues at A6 with
; the SP from A5. If not, it adds the code $0100 to D7. No code of this ROM sets the flag.
;
; In:    A5, A6  the SP and the continuation, if tmBusErrOK is set
; Out:   does not return: continues at A6 or at ExceptionHandler
; Uses:  D7, SP
; Name:  Apple, USTStartUp.a:514
; Apple: OS/StartMgr/USTStartUp.a:514-521
;---------------------------------------------------------------------------------------------------
BusError:
        BTST      #tmBusErrOK,D7
        BEQ.S     BusError.isError              ; not expected
        MOVEA.L   A5,SP
        JMP       (A6)
BusError.isError:
        ORI.W     #$100,D7
        BRA.W     ExceptionHandler

;---------------------------------------------------------------------------------------------------
; AdrError                                                                                  $000ACC
;
; The routine for an address error, in the tests. It adds the code $0200 to D7.
;
; Out:   does not return: continues at ExceptionHandler
; Uses:  D7
; Name:  Apple, USTStartUp.a:522
; Apple: OS/StartMgr/USTStartUp.a:522-524
;---------------------------------------------------------------------------------------------------
AdrError:
        ORI.W     #$200,D7
        BRA.W     ExceptionHandler

;---------------------------------------------------------------------------------------------------
; illError                                                                                  $000AD4
;
; The routine for an illegal instruction, in the tests. It adds the code $0300 to D7.
;
; Out:   does not return: continues at ExceptionHandler
; Uses:  D7
; Name:  Apple, USTStartUp.a:525
; Apple: OS/StartMgr/USTStartUp.a:525-527
;---------------------------------------------------------------------------------------------------
illError:
        ORI.W     #$300,D7
        BRA.W     ExceptionHandler

;---------------------------------------------------------------------------------------------------
; ZerError                                                                                  $000ADC
;
; The routine for a division by zero, in the tests. It adds the code $0400 to D7.
;
; Out:   does not return: continues at ExceptionHandler
; Uses:  D7
; Name:  Apple, USTStartUp.a:528
; Apple: OS/StartMgr/USTStartUp.a:528-530
;---------------------------------------------------------------------------------------------------
ZerError:
        ORI.W     #$400,D7
        BRA.W     ExceptionHandler

;---------------------------------------------------------------------------------------------------
; ChkError                                                                                  $000AE4
;
; The routine for the CHK instruction, in the tests. It adds the code $0500 to D7.
;
; Out:   does not return: continues at ExceptionHandler
; Uses:  D7
; Name:  Apple, USTStartUp.a:531
; Apple: OS/StartMgr/USTStartUp.a:531-533
;---------------------------------------------------------------------------------------------------
ChkError:
        ORI.W     #$500,D7
        BRA.W     ExceptionHandler

;---------------------------------------------------------------------------------------------------
; xTrapx                                                                                    $000AEC
;
; The routine for the TRAPV instruction, in the tests. It adds the code $0600 to D7.
;
; Out:   does not return: continues at ExceptionHandler
; Uses:  D7
; Name:  Apple, USTStartUp.a:534
; Apple: OS/StartMgr/USTStartUp.a:534-536
;---------------------------------------------------------------------------------------------------
xTrapx:
        ORI.W     #$600,D7
        BRA.W     ExceptionHandler

;---------------------------------------------------------------------------------------------------
; PrivError                                                                                 $000AF4
;
; The routine for a privilege violation, in the tests. It adds the code $0700 to D7.
;
; Out:   does not return: continues at ExceptionHandler
; Uses:  D7
; Name:  Apple, USTStartUp.a:537
; Apple: OS/StartMgr/USTStartUp.a:537-539
;---------------------------------------------------------------------------------------------------
PrivError:
        ORI.W     #$700,D7
        BRA.W     ExceptionHandler

;---------------------------------------------------------------------------------------------------
; Trace                                                                                     $000AFC
;
; The routine for a trace, in the tests. It adds the code $0800 to D7.
;
; Out:   does not return: continues at ExceptionHandler
; Uses:  D7
; Name:  Apple, USTStartUp.a:540
; Apple: OS/StartMgr/USTStartUp.a:540-542
;---------------------------------------------------------------------------------------------------
Trace:
        ORI.W     #$800,D7
        BRA.W     ExceptionHandler

;---------------------------------------------------------------------------------------------------
; LineA                                                                                     $000B04
;
; The routine for an A-line instruction, in the tests. It adds the code $0900 to D7.
;
; Out:   does not return: continues at ExceptionHandler
; Uses:  D7
; Name:  Apple, USTStartUp.a:543
; Apple: OS/StartMgr/USTStartUp.a:543-545
;---------------------------------------------------------------------------------------------------
LineA:
        ORI.W     #$900,D7
        BRA.W     ExceptionHandler

;---------------------------------------------------------------------------------------------------
; LineF                                                                                     $000B0C
;
; The routine for an F-line instruction, in the tests. It adds the code $0A00 to D7.
;
; Out:   does not return: continues at ExceptionHandler
; Uses:  D7
; Name:  Apple, USTStartUp.a:546
; Apple: OS/StartMgr/USTStartUp.a:546-548
;---------------------------------------------------------------------------------------------------
LineF:
        ORI.W     #$A00,D7
        BRA.W     ExceptionHandler

;---------------------------------------------------------------------------------------------------
; NotAss                                                                                    $000B14
;
; The routine for a vector that has no use, in the tests. It adds the code $0B00 to D7.
;
; Out:   does not return: continues at ExceptionHandler
; Uses:  D7
; Name:  Apple, USTStartUp.a:549
; Apple: OS/StartMgr/USTStartUp.a:549-551
;---------------------------------------------------------------------------------------------------
NotAss:
        ORI.W     #$B00,D7
        BRA.W     ExceptionHandler

;---------------------------------------------------------------------------------------------------
; cpProtocol                                                                                $000B1C
;
; The routine for a coprocessor protocol violation, which a 68000 does not have, in the tests. It
; adds the code $0C00 to D7.
;
; Out:   does not return: continues at ExceptionHandler
; Uses:  D7
; Name:  Apple, USTStartUp.a:552
; Apple: OS/StartMgr/USTStartUp.a:552-554
;---------------------------------------------------------------------------------------------------
cpProtocol:
        ORI.W     #$C00,D7
        BRA.W     ExceptionHandler

;---------------------------------------------------------------------------------------------------
; FormatX                                                                                   $000B24
;
; The routine for a bad format of an exception frame, which a 68000 does not have, in the tests. It
; adds the code $0D00 to D7.
;
; Out:   does not return: continues at ExceptionHandler
; Uses:  D7
; Name:  Apple, USTStartUp.a:555
; Apple: OS/StartMgr/USTStartUp.a:555-557
;---------------------------------------------------------------------------------------------------
FormatX:
        ORI.W     #$D00,D7
        BRA.W     ExceptionHandler

;---------------------------------------------------------------------------------------------------
; SpurInterrupt                                                                             $000B2C
;
; The routine for a spurious interrupt, or an interrupt from a chip without a vector, in the tests.
; It adds the code $0E00 to D7.
;
; Out:   does not return: continues at ExceptionHandler
; Uses:  D7
; Name:  Apple, USTStartUp.a:558
; Apple: OS/StartMgr/USTStartUp.a:558-560
;---------------------------------------------------------------------------------------------------
SpurInterrupt:
        ORI.W     #$E00,D7
        BRA.W     ExceptionHandler

;---------------------------------------------------------------------------------------------------
; TstTrapN                                                                                  $000B34
;
; The routine for one of the instructions TRAP #0 to TRAP #15, in the tests. It adds the code $0F00
; to D7.
;
; Out:   does not return: continues at ExceptionHandler
; Uses:  D7
; Name:  ours. Apple: Trap#N, USTStartUp.a:561. A label cannot have a #
; Apple: OS/StartMgr/USTStartUp.a:561-563
;---------------------------------------------------------------------------------------------------
TstTrapN:
        ORI.W     #$F00,D7
        BRA.S     ExceptionHandler

;---------------------------------------------------------------------------------------------------
; IntLevel1                                                                                 $000B3A
;
; The routine for an interrupt of level 1, from the VIA, in the tests. It adds the code $1000 to D7.
;
; Out:   does not return: continues at ExceptionHandler
; Uses:  D7
; Name:  Apple, USTStartUp.a:564
; Apple: OS/StartMgr/USTStartUp.a:564-566
;---------------------------------------------------------------------------------------------------
IntLevel1:
        ORI.W     #$1000,D7
        BRA.S     ExceptionHandler

;---------------------------------------------------------------------------------------------------
; IntLevel2                                                                                 $000B40
;
; The routine for an interrupt of level 2, from the SCC or the sound chip, in the tests. It adds the
; code $1100 to D7.
;
; Out:   does not return: continues at ExceptionHandler
; Uses:  D7
; Name:  Apple, USTStartUp.a:567
; Apple: OS/StartMgr/USTStartUp.a:567-569
;---------------------------------------------------------------------------------------------------
IntLevel2:
        ORI.W     #$1100,D7
        BRA.S     ExceptionHandler

;---------------------------------------------------------------------------------------------------
; IntLevel3                                                                                 $000B46
;
; The routine for an interrupt of level 3, in the tests. No chip of this machine has this level. It
; adds the code $1200 to D7.
;
; Out:   does not return: continues at ExceptionHandler
; Uses:  D7
; Name:  Apple, USTStartUp.a:570
; Apple: OS/StartMgr/USTStartUp.a:570-572
;---------------------------------------------------------------------------------------------------
IntLevel3:
        ORI.W     #$1200,D7
        BRA.S     ExceptionHandler

;---------------------------------------------------------------------------------------------------
; IntLevel4                                                                                 $000B4C
;
; The routine for an interrupt of level 4, the programmer's switch in this machine, in the tests. It
; adds the code $1300 to D7.
;
; Out:   does not return: continues at ExceptionHandler
; Uses:  D7
; Name:  Apple, USTStartUp.a:573
; Apple: OS/StartMgr/USTStartUp.a:573-575
;---------------------------------------------------------------------------------------------------
IntLevel4:
        ORI.W     #$1300,D7
        BSET      #tmNMI,D7                     ; the programmer pushed the switch
        BRA.S     ExceptionHandler

;---------------------------------------------------------------------------------------------------
; IntLevel5                                                                                 $000B56
;
; The routine for an interrupt of level 5, in the tests. It gets the same flag as level 4. It adds
; the code $1400 to D7.
;
; Out:   does not return: continues at ExceptionHandler
; Uses:  D7
; Name:  Apple, USTStartUp.a:577
; Apple: OS/StartMgr/USTStartUp.a:577-578
;---------------------------------------------------------------------------------------------------
IntLevel5:
        ORI.W     #$1400,D7
        BSET      #tmNMI,D7                     ; the flag of the programmer's switch, as for level 4
        BRA.S     ExceptionHandler

;---------------------------------------------------------------------------------------------------
; IntLevel6                                                                                 $000B60
;
; The routine for an interrupt of level 6, in the tests. It gets the same flag as level 4. It adds
; the code $1500 to D7.
;
; Out:   does not return: continues at ExceptionHandler
; Uses:  D7
; Name:  Apple, USTStartUp.a:583
; Apple: OS/StartMgr/USTStartUp.a:583-590. There it switches the power off
;---------------------------------------------------------------------------------------------------
IntLevel6:
        ORI.W     #$1500,D7
        BSET      #tmNMI,D7                     ; the flag of the programmer's switch, as for level 4
        BRA.S     ExceptionHandler

;---------------------------------------------------------------------------------------------------
; IntLevel7                                                                                 $000B6A
;
; The routine for an interrupt of level 7, in the tests. It gets the same flag as level 4. It adds
; the code $1600 to D7.
;
; Out:   does not return: continues at ExceptionHandler
; Uses:  D7
; Name:  Apple, USTStartUp.a:592
; Apple: OS/StartMgr/USTStartUp.a:646-650
;---------------------------------------------------------------------------------------------------
IntLevel7:
        ORI.W     #$1600,D7
        BSET      #tmNMI,D7                     ; the flag of the programmer's switch, as for level 4
        BRA.S     ExceptionHandler

;---------------------------------------------------------------------------------------------------
; TstFpBranch                                                                               $000B74
;
; The routine for the 68881: branch on an unordered condition, in the tests. It adds the code $1700
; to D7.
;
; Out:   does not return: continues at ExceptionHandler
; Uses:  D7
; Name:  ours. Apple: FPCP#1, USTStartUp.a:653. A label cannot have a #
; Apple: OS/StartMgr/USTStartUp.a:653-656
;---------------------------------------------------------------------------------------------------
TstFpBranch:
        ORI.W     #$1700,D7
        BRA.S     ExceptionHandler

;---------------------------------------------------------------------------------------------------
; TstFpInexact                                                                              $000B7A
;
; The routine for the 68881: inexact result, in the tests. It adds the code $1800 to D7.
;
; Out:   does not return: continues at ExceptionHandler
; Uses:  D7
; Name:  ours. Apple: FPCP#2, USTStartUp.a:657. A label cannot have a #
; Apple: OS/StartMgr/USTStartUp.a:657-660
;---------------------------------------------------------------------------------------------------
TstFpInexact:
        ORI.W     #$1800,D7
        BRA.S     ExceptionHandler

;---------------------------------------------------------------------------------------------------
; TstFpZeroDiv                                                                              $000B80
;
; The routine for the 68881: division by zero, in the tests. It adds the code $1900 to D7.
;
; Out:   does not return: continues at ExceptionHandler
; Uses:  D7
; Name:  ours. Apple: FPCP#3, USTStartUp.a:661. A label cannot have a #
; Apple: OS/StartMgr/USTStartUp.a:661-664
;---------------------------------------------------------------------------------------------------
TstFpZeroDiv:
        ORI.W     #$1900,D7
        BRA.S     ExceptionHandler

;---------------------------------------------------------------------------------------------------
; TstFpUnderflow                                                                            $000B86
;
; The routine for the 68881: underflow, in the tests. It adds the code $1A00 to D7.
;
; Out:   does not return: continues at ExceptionHandler
; Uses:  D7
; Name:  ours. Apple: FPCP#4, USTStartUp.a:665. A label cannot have a #
; Apple: OS/StartMgr/USTStartUp.a:665-668
;---------------------------------------------------------------------------------------------------
TstFpUnderflow:
        ORI.W     #$1A00,D7
        BRA.S     ExceptionHandler

;---------------------------------------------------------------------------------------------------
; TstFpOperand                                                                              $000B8C
;
; The routine for the 68881: operand error, in the tests. It adds the code $1B00 to D7.
;
; Out:   does not return: continues at ExceptionHandler
; Uses:  D7
; Name:  ours. Apple: FPCP#5, USTStartUp.a:669. A label cannot have a #
; Apple: OS/StartMgr/USTStartUp.a:669-672
;---------------------------------------------------------------------------------------------------
TstFpOperand:
        ORI.W     #$1B00,D7
        BRA.S     ExceptionHandler

;---------------------------------------------------------------------------------------------------
; TstFpOverflow                                                                             $000B92
;
; The routine for the 68881: overflow, in the tests. It adds the code $1C00 to D7.
;
; Out:   does not return: continues at ExceptionHandler
; Uses:  D7
; Name:  ours. Apple: FPCP#6, USTStartUp.a:673. A label cannot have a #
; Apple: OS/StartMgr/USTStartUp.a:673-676
;---------------------------------------------------------------------------------------------------
TstFpOverflow:
        ORI.W     #$1C00,D7
        BRA.S     ExceptionHandler

;---------------------------------------------------------------------------------------------------
; TstFpNaN                                                                                  $000B98
;
; The routine for the 68881: signaling NaN, in the tests. It adds the code $1D00 to D7.
;
; Out:   does not return: continues at ExceptionHandler
; Uses:  D7
; Name:  ours. Apple: FPCP#7, USTStartUp.a:677. A label cannot have a #
; Apple: OS/StartMgr/USTStartUp.a:677-680
;---------------------------------------------------------------------------------------------------
TstFpNaN:
        ORI.W     #$1D00,D7
        BRA.S     ExceptionHandler

;---------------------------------------------------------------------------------------------------
; PMMUConfig                                                                                $000B9E
;
; The routine for the 68851: configuration error, in the tests. It adds the code $1E00 to D7.
;
; Out:   does not return: continues at ExceptionHandler
; Uses:  D7
; Name:  Apple, USTStartUp.a:681
; Apple: OS/StartMgr/USTStartUp.a:681-684
;---------------------------------------------------------------------------------------------------
PMMUConfig:
        ORI.W     #$1E00,D7
        BRA.S     ExceptionHandler

;---------------------------------------------------------------------------------------------------
; PMMUillegal                                                                               $000BA4
;
; The routine for the 68851: illegal operation, in the tests. It adds the code $1F00 to D7.
;
; Out:   does not return: continues at ExceptionHandler
; Uses:  D7
; Name:  Apple, USTStartUp.a:685
; Apple: OS/StartMgr/USTStartUp.a:685-688
;---------------------------------------------------------------------------------------------------
PMMUillegal:
        ORI.W     #$1F00,D7
        BRA.S     ExceptionHandler

;---------------------------------------------------------------------------------------------------
; PMMUAccess                                                                                $000BAA
;
; The routine for the 68851: access level violation, in the tests. It adds the code $2000 to D7.
; ExceptionHandler is the common end of all these routines. The Sad Mac or the Test Manager shows
; the code of the exception in the high byte of D7.W. The low byte is the code of the test in which
; it occurred.
;
; In:    D7    the flags, and the major code with the code of the exception
; Out:   does not return: continues at ERROR2HANDLER. D6.L = the address of the exception frame
; Uses:  D6, D7, SP
; Name:  Apple, USTStartUp.a:689
; Apple: OS/StartMgr/USTStartUp.a:689-698
;---------------------------------------------------------------------------------------------------
PMMUAccess:
        ORI.W     #$2000,D7
ExceptionHandler:
        BSET      #tmExcp,D7                    ; an exception occurred
        MOVE.L    SP,D6                         ; the minor code: where the exception frame is
        MOVEA.W   #$2000,SP                     ; a new stack
        JMP       ERROR2HANDLER(PC)

;---------------------------------------------------------------------------------------------------
; StartTest1                                                                                $000BBC
;
; The self-test at each start and restart. It switches the chips on, does a test of each part, finds
; the size of the RAM and plays the startup sound. These tests are critical: an error goes to
; ERROR2HANDLER, with a sound and the Sad Mac. After the sound there are tests that are not
; critical: SCC, VIA and sound chip. NCERRORHANDLER keeps their errors in the parameter RAM, and the
; start continues.
;
; Until the size of the RAM is known, each test returns through A6 and not through the stack. D7 has
; flags in the high word and the code of the test in the low word (major code). D6 is the minor
; code: 0 = no error. If the test jumper is there (bit 2 of port B is 0), the machine does not
; start. ERROR2HANDLER then goes to the Test Manager, which gets commands from a test computer.
;
; In:    none
; Out:   to StartInit1: A6 = the end of the RAM, A5 = the start of the RAM disk or A6, SP = half of
;        A5, D6 = 0, D7.W = 0
; Uses:  all
; Apple: OS/StartMgr/USTStartUp.a:705-1361 (a later form, for many machines)
;---------------------------------------------------------------------------------------------------
StartTest1:
        MOVEA.W   #$2000,SP
        MOVEQ     #0,D7                         ; no flags, no error
        MOVEQ     #0,D6                         ; no minor code
        ; The vectors go to address 0 first of all. No test examined this RAM, nor that of the stack
        ; at $2000.
        LEA       STARTTEST(PC),A0
        SUBA.L    A1,A1
        MOVE.W    #$3F,D0                       ; 64 vectors
StartTest1.vector:
        MOVE.L    (A0)+,(A1)+
        DBF       D0,StartTest1.vector
        MOVE.W    #$2300,SR                     ; the programmer's switch (level 4) can interrupt. IntLevel4 shows it as an error
        ; Is there a test ROM at $F80000? It starts with $55AAAA55 and the address of its code.
        MOVE.L    #tstRomSign,D1
        MOVE.L    DiagROM,D0
        CMP.L     D1,D0
        BNE.S     StartTest1.noDiagRom
        LEA       StartTest1.noDiagRom(PC),A1   ; the test ROM can continue the start at A1
        MOVEM.L   DiagROM,D0/A0                 ; A0 = the address of its code
        JMP       (A0)
        ; The VIA, code 6. The test is that no exception occurs, thus the chip answers.
StartTest1.noDiagRom:
        BCLR      #tmBusErrOK,D7                ; from here a bus error is an error
        MOVEQ     #0,D1
        MOVE.W    #tmErrVIA1,D7
        LEA       $F70000,A1                    ; A1 = the VIA
        BSET      #vPMreq,vBufB(A1)             ; no request to the power chip
        MOVE.B    #$B9,vDIRB(A1)                ; the inputs are bits 1, 2 and 6
        BCLR      #vSync,vBufB(A1)              ; the SCC gets the clock of an external modem. InitVIA sets the usual clock again
        LEA       $F70000,A2
        BTST      #2,vBufB(A2)                  ; vTestJ, the test jumper
        BNE.S     StartTest1.noJumper           ; bit 2 = 1: no jumper
        BSET      #tmTest,D7                    ; the jumper is there
        ; The power, code $14. The first command switches the modem off. The second one switches on:
        ; SWIM, SCC, serial driver chips and -5 V. The minor code is the error of the power chip.
StartTest1.noJumper:
        MOVE.W    #$14,D7
        LEA       StartTest1.modemOff(PC),A6
        MOVE.W    #powerCntl*256+1,D0           ; a command with 1 byte
        MOVE.L    #$8000000,D1                  ; $08: bit 7 = 0: off, bit 3 = the modem
        JMP       QUASIPWRMGR(PC)
StartTest1.modemOff:
        MOVE.W    A0,D6
        TST.L     D6
        BNE.W     ERROR2HANDLER
        LEA       StartTest1.powerOn(PC),A6
        MOVE.W    #powerCntl*256+1,D0
        MOVE.L    #-$2D000000,D1                ; $D3: bit 7 = 1: on, bits 0, 1, 4 and 6
        JMP       QUASIPWRMGR(PC)
StartTest1.powerOn:
        MOVE.W    A0,D6
        TST.L     D6
        BNE.W     ERROR2HANDLER                 ; the power chip did not answer
ROMCHK:
        MOVE.W    #tmErrROM,D7                  ; test 1: ROM checksum
        LEA       StartTest1.romDone(PC),A6
        JMP       StartUpROMTest(PC)
StartTest1.romDone:
        TST.L     D6
        BNE.W     ERROR2HANDLER                 ; the sum is not correct
        ; The self-test of the power chip, code $10 (ErrPmgrSt, STEqu.a:196). The Developer Note of
        ; the machine gives other numbers for 4 tests: $15 for this one, $16 for the size of the
        ; RAM, and $10 and $11 for the screen memory.
        CLR.W     D7
        MOVE.W    #$10,D7
        MOVE.W    #-$1400,D0                    ; the command $EC (PmgrSelfTest, PowerPrivEqu.a:890), no data
        LEA       StartTest1.selfTested(PC),A6
        JMP       QUASIPWRMGR(PC)
        ; D6 becomes the low word of D1, then the error of the transfer. The reply is at the
        ; left end of D1. It has 1 byte: 0 = good, bit 0 = its ROM is bad, bits 1 and 2 = its RAM.
        ; The test uses only bits 15-0 of D1, thus a bad result always looks good.
StartTest1.selfTested:
        MOVE.W    A0,D6
        SWAP      D6
        MOVE.W    D1,D6                         ; the reply
        SWAP      D6
        TST.L     D6
        BNE.W     ERROR2HANDLER                 ; no answer, or a bad result
        MOVE.W    #$83,D7                       ; the address lines of the screen memory, code $83
        LEA       StartTest1.addrTested(PC),A6
        JMP       VRAMADDRTEST(PC)
StartTest1.addrTested:
        TST.L     D6
        BNE.W     ERROR2HANDLER
        MOVE.W    #$82,D7                       ; the data lines of the screen memory, code $82
        LEA       StartTest1.vramTested(PC),A6
        JMP       VRAMDATATEST(PC)
StartTest1.vramTested:
        TST.L     D6
        BNE.W     ERROR2HANDLER
        ; The end of the screen memory is a good stack now, for SIZEMEMORY.
        LEA       $FB0000,SP
        MOVE.W    #readINT*256,D0               ; the cause of the interrupt, no data
        LEA       StartTest1.haveCause(PC),A6
        JMP       QUASIPWRMGR(PC)
        ; The reply is the first byte of D1. Its bit 3 is 1 after a reset of the power chip. Then
        ; the start is cold, with a test of the RAM (Apple, StartInit.a:800-803).
StartTest1.haveCause:
        BTST      #$1B,D1                       ; bit 3 of the reply
        BEQ.S     StartTest1.chips              ; no reset
        CLR.L     WarmStart                     ; StartInit1 tests all the RAM below the RAM disk
        ; The SCSI chip, code $B, and the SWIM, code $C: a read of their registers. The test is that
        ; no exception occurs.
StartTest1.chips:
        MOVE.W    #$B,D7
        LEA       $F90000,A2
        MOVE.B    sICR(A2),D0
        MOVE.W    #$C,D7
        LEA       $F6E1FF,A2
        TST.B     q7L(A2)
        MOVE.B    q6H(A2),D0
        MOVE.W    #tmErrData,D7                 ; test $E: data bus, with the 8 bytes from address 0
        SUBA.L    A0,A0
        LEA       StartTest1.dataDone(PC),A6
        JMP       DataBusTest(PC)
StartTest1.dataDone:
        TST.L     D6
        BNE.W     ERROR2HANDLER                 ; a data line is bad
        ; The size of the RAM, code $11. The number in D0 asks SIZEMEMORY for a test of the first
        ; $400 bytes too. An error does not come back here.
        MOVE.W    #$11,D7
        LEA       StartTest1.haveSize(PC),A6
        MOVE.L    #$22BBF0E1,D0
        JMP       SIZEMEMORY(PC)
        ; The size of the RAM disk: the byte $76 of the parameter RAM. The power chip has it at its
        ; own address $46. The unit is 64 KB.
StartTest1.haveSize:
        MOVE.W    #xPramRead*256+2,D0           ; read, with 2 bytes: the address and the number of bytes
        MOVE.L    #$46010000,D1                 ; the address $46, 1 byte
        LEA       StartTest1.haveDisk(PC),A6
        JMP       QUASIPWRMGR(PC)
StartTest1.haveDisk:
        CMPA.W    #0,A0                         ; an error of the power chip?
        BNE.W     ERROR2HANDLER
        ; D6 = the size of the RAM from SIZEMEMORY. USP keeps it. The stack goes below the RAM disk.
        MOVEA.L   D6,A0
        MOVE.L    A0,USP
        LSR.L     #8,D1                         ; the byte is at the left end: now it is the size in bytes
        SUBA.L    D1,A0
        CMPA.L    #$80000,A0                    ; must be 512 KB or more
        BLT.S     StartTest1.noDisk             ; less: do not use the RAM disk
        MOVE.L    A0,D6
StartTest1.noDisk:
        MOVEA.L   D6,SP
        ; The startup sound.
        MOVEQ     #0,D6
        LEA       SndBase,A3
        MOVEQ     #$28,D0                       ; no use: BootBeep loads D0 itself
        BSR.W     BootBeep
        CLR.B     $804(A3)                      ; clears the interrupt of the sound chip
        ; The tests that are not critical. In each, D6 = 0 is good. After an error, NCERRORHANDLER
        ; comes back to the next test.
        ; First the registers of the SCC, code $84.
        MOVEQ     #0,D6
        LEA       StartTest1.regsDone(PC),A6
        MOVE.W    #$84,D7
        JMP       SCCRegTest(PC)
StartTest1.regsDone:
        LEA       StartTest1.timerSCC(PC),A6
        TST.L     D6
        BNE.W     NCERRORHANDLER
        ; The timers of the SCC, code $86.
StartTest1.timerSCC:
        LEA       StartTest1.timerDone(PC),A6
        MOVE.W    #$86,D7
        JMP       SCCTimerTest(PC)
StartTest1.timerDone:
        LEA       StartTest1.loopSCC(PC),A6
        TST.L     D6
        BNE.W     NCERRORHANDLER
        ; The SCC sends data to itself, code $85.
StartTest1.loopSCC:
        LEA       StartTest1.loopDone(PC),A6
        MOVE.W    #$85,D7
        JMP       SCCLoopTest(PC)
StartTest1.loopDone:
        LEA       StartTest1.testVIA(PC),A6
        TST.L     D6
        BNE.W     NCERRORHANDLER
        ; The VIA, code $87.
StartTest1.testVIA:
        LEA       StartTest1.viaDone(PC),A6
        MOVE.W    #$87,D7
        JMP       VIATest(PC)
StartTest1.viaDone:
        LEA       StartTest1.testSound(PC),A6
        TST.L     D6
        BNE.W     NCERRORHANDLER
        ; The sound chip, code $89.
StartTest1.testSound:
        LEA       StartTest1.soundDone(PC),A6
        MOVE.W    #$89,D7
        JMP       TESTASC(PC)
StartTest1.soundDone:
        LEA       StartTest1.testPRAM(PC),A6
        TST.L     D6
        BNE.W     NCERRORHANDLER
        ; The parameter RAM, code $8A. This test does nothing in this ROM.
StartTest1.testPRAM:
        LEA       StartTest1.pramDone(PC),A6
        MOVE.W    #$8A,D7
        JMP       PramTest(PC)
StartTest1.pramDone:
        LEA       StartTest1.highData(PC),A6
        TST.L     D6
        BNE.W     NCERRORHANDLER
        ; Two more critical tests: the data bus again, code 8, with the 8 bytes below the end of the
        ; RAM for programs.
StartTest1.highData:
        MOVE.W    #8,D7
        MOVEA.L   SP,A0
        SUBQ.W    #8,A0                         ; SP: the RAM disk is above it
        LEA       StartTest1.highDone(PC),A6
        JMP       DataBusTest(PC)
StartTest1.highDone:
        TST.L     D6
        BNE.W     StartTest1.end                ; a data line is bad
        MOVE.W    #tmErrAddr,D7                 ; test 5: address lines
        MOVEA.L   SP,A0
        LEA       StartTest1.addrDone(PC),A6
        JMP       AddrLineTest(PC)
StartTest1.addrDone:
        TST.L     D6
        BNE.S     StartTest1.end
        CLR.W     D7                            ; no error
        ; The tests of the RAM changed the vectors. Copy them to address 0 again.
StartTest1.end:
        LEA       STARTTEST(PC),A0
        SUBA.L    A1,A1
        MOVE.W    #$3F,D0
StartTest1.vector2:
        MOVE.L    (A0)+,(A1)+
        DBF       D0,StartTest1.vector2
        TST.L     D6
        BNE.W     ERROR2HANDLER                 ; code 8 or 5
        BTST      #tmTest,D7
        BNE.W     POSTPROC                      ; the jumper is there: do not start
        ; Read the size of the RAM disk again, because the tests changed the registers. This error
        ; has the code 0.
        MOVE.W    #xPramRead*256+2,D0
        MOVE.L    #$46010000,D1
        LEA       StartTest1.haveDisk2(PC),A6
        JMP       QUASIPWRMGR(PC)
StartTest1.haveDisk2:
        MOVE.W    A0,D6
        TST.L     D6
        BNE.W     ERROR2HANDLER
        MOVE.L    USP,A6                        ; the end of the RAM
        MOVEA.L   A6,A5
        MOVE.L    A6,D0
        LSR.L     #8,D1                         ; the size of the RAM disk
        SUB.L     D1,D0
        CMPI.L    #$80000,D0                    ; 512 KB
        BLT.S     StartTest1.noDisk2            ; less than 512 KB for programs: no RAM disk
        MOVEA.L   D0,A5
StartTest1.noDisk2:
        MOVE.L    A5,D0
        LSR.L     #1,D0
        BCLR      #0,D0                         ; an even address
        MOVEA.L   D0,SP                         ; the stack is in the middle
        JMP       StartInit1(PC)
TJump:
        ; The critical tests of the Test Manager. Each word is the distance from TJump.
        DC.W      SIZEMEMORY-TJump              ; 0: the size of the RAM
        DC.W      DataBusTest-TJump             ; 1: data bus
        DC.W      Mod3Test-TJump                ; 2: RAM
        DC.W      AddrLineTest-TJump            ; 3: address lines
        DC.W      RomTest-TJump                 ; 4: ROM, even and odd bytes
        DC.W      RevMod3Test-TJump             ; 5: RAM, in the other direction
        DC.W      ExtRAMTest-TJump              ; 6: RAM, a long test
        DC.W      NoTest-TJump                  ; 7: no test
MAXTEST: DC.W    8                              ; the number of tests in TJump
        ; The other tests of the Test Manager. Each word is the distance from NJUMP.
NJUMP:  DC.W      MAPRAMDATATEST-NJUMP          ; 0: RAM of the address mapper, data
        DC.W      MAPRAMUNIQTEST-NJUMP          ; 1: RAM of the address mapper, addresses
        DC.W      VRAMDATATEST-NJUMP            ; 2: screen memory, data
        DC.W      VRAMADDRTEST-NJUMP            ; 3: screen memory, addresses
        DC.W      SCCRegTest-NJUMP              ; 4: registers of the SCC
        DC.W      SCCLoopTest-NJUMP             ; 5: data of the SCC
        DC.W      SCCTimerTest-NJUMP            ; 6: timers of the SCC
        DC.W      VIATest-NJUMP                 ; 7: VIA
        DC.W      TestSCSI-NJUMP                ; 8: SCSI chip
        DC.W      TESTASC-NJUMP                 ; 9: sound chip
        DC.W      PramTest-NJUMP                ; 10: parameter RAM, no test
MAXNTST: DC.W    11                             ; the number of tests in NJUMP
