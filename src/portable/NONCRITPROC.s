; NONCRITPROC.s
; Tests of the screen memory, the address map, the SCC, the VIA, the SCSI chip and the sound chip
; $002068-$0027E2
;
; The start of CRITPROC.s also tells about this file.
;
; FAULTS. scclp, regLoop and TESTASC have faults.

;---------------------------------------------------------------------------------------------------
; VRAMADDRTEST                                                                              $002068
;
; Tests the 15 address lines of the screen memory (32 KB). It writes a byte to each of 30
; addresses, and then reads them all. The bytes are different, but offsets 1 and $7FFD have the
; same byte, $10. The offsets have one 1 bit ($4000, $2000 ... 1), or one 0 bit
; ($3FFF, $5FFF ... $7FFE). If a line is bad, 2 of the addresses are the same place, and one of its
; bytes is wrong.
;
; Map:   VRAMADDRTEST and NONCRITPROC
; In:    D6.L  0
;        A6    the return address. The code uses no stack
; Out:   D6.L  0 = good. If not: the offset in the high word, then the byte that was written, then
;              the byte that was read. The low 4 bits or the high 4 bits of the written byte give
;              the line
; Uses:  D0-D3, D6, A0
; Apple: OS/StartMgr/USTNonCritTsts.a:280-331 (VramAddrTest)
;---------------------------------------------------------------------------------------------------
VRAMADDRTEST:
NONCRITPROC:
        MOVEQ     #0,D0
        LEA       HcVideoStart,A0
        MOVE.W    #$4000,D0                     ; the first offset with one 1 bit
        MOVEQ     #$1E,D1                       ; its data: $1E, $1D and so on, down to $10
        MOVE.W    #$E0,D2                       ; the data for the offsets with one 0 bit: $E0, $D0 and so on, down to $00
VRAMADDRTEST.wloop:
        MOVE.B    D1,0(A0,D0.W)
        EORI.W    #$7FFF,D0                     ; now the offset with one 0 bit at the same place
        MOVE.B    D2,0(A0,D0.W)
        SUBQ.B    #1,D1                         ; the next number of a line
        ; The high 4 bits go to the right end, one less, and back.
        ROR.W     #4,D2
        SUBQ.B    #1,D2
        ROL.W     #4,D2
        EORI.W    #$7FFF,D0                     ; the offset with one 1 bit again
        LSR.W     #1,D0                         ; the next line
        BNE.S     VRAMADDRTEST.wloop
        ; Read the bytes in the same order.
        MOVE.W    #$4000,D0
        MOVEQ     #$1E,D1
        MOVE.W    #$E0,D2
VRAMADDRTEST.rdloop:
        MOVE.B    0(A0,D0.W),D3
        CMP.B     D1,D3
        BNE.S     VRAMADDRTEST.failones         ; an error at the offset with one 1 bit
        EORI.W    #$7FFF,D0
        MOVE.B    0(A0,D0.W),D3
        CMP.B     D2,D3
        BNE.S     VRAMADDRTEST.failzeros        ; an error at the offset with one 0 bit
        SUBQ.B    #1,D1
        ROR.W     #4,D2
        SUBQ.B    #1,D2
        ROL.W     #4,D2
        EORI.W    #$7FFF,D0
        LSR.W     #1,D0
        BNE.S     VRAMADDRTEST.rdloop
        BRA.S     VRAMADDRTEST.done
VRAMADDRTEST.failones:
        MOVE.W    D0,D6                         ; the offset
        MOVEQ     #$10,D2
        ASL.L     D2,D6
        MOVE.B    D1,D6                         ; the written byte
        ASL.W     #8,D6
        MOVE.B    D3,D6                         ; the byte in the memory
        BRA.S     VRAMADDRTEST.done
VRAMADDRTEST.failzeros:
        MOVE.W    D0,D6
        MOVEQ     #$10,D1
        ASL.L     D1,D6
        MOVE.B    D2,D6
        ASL.W     #8,D6
        MOVE.B    D3,D6
VRAMADDRTEST.done:
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; VRAMDATATEST                                                                              $0020E2
;
; Tests all 32 KB of the screen memory with Mod3Test, and then with RevMod3Test if there is no
; error. The patterns are in the memory of the picture. It is not known if the
; display is on at this time: no code before this sets its contrast.
;
; In:    D6.L  0
;        A6    the return address. The code uses no stack
; Out:   D6.B  a bit mask of the bad data lines. The screen memory has only 8 data lines. D6.L is 0
;              if all is good
; Uses:  D0-D6, A0-A3
; Apple: OS/StartMgr/USTNonCritTsts.a:349-365
;---------------------------------------------------------------------------------------------------
VRAMDATATEST:
        MOVEA.L   A6,A3                         ; A6 is for the calls below
        LEA       HcVideoStart,A0
        LEA       HcVideoEnd,A1
        LEA       VRAMDATATEST.upDone(PC),A6
        JMP       Mod3Test(PC)
VRAMDATATEST.upDone:
        TST.L     D6
        BNE.S     VRAMDATATEST.vidramfail
        LEA       VRAMDATATEST.vidramfail(PC),A6
        JMP       RevMod3Test(PC)
VRAMDATATEST.vidramfail:
        MOVE.L    D6,D0                         ; put the 2 bytes of the mask together
        ASR.W     #8,D0
        OR.B      D0,D6
        MOVEA.L   A3,A6
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; MAPRAMDATATEST                                                                            $00210E
;
; Tests the RAM of the address mapper: 16 registers of 3 bits, at the odd addresses from $FC0001 to
; $FC001F. For each of 8 values, it writes the value to all registers and reads them back. The test
; does not put the old values back. This is test $80 of the Test Manager. The start does not do it.
;
; In:    D6.L  0
;        A6    the return address. The code uses no stack
; Out:   D6.L  0 = good. If not: the offset of the register in the high word, then the value that
;              was written, then the value that was read
; Uses:  D0-D3, D6, A0, A1
; Apple: OS/StartMgr/USTNonCritTsts.a:386-414
;---------------------------------------------------------------------------------------------------
MAPRAMDATATEST:
        LEA       MapperBase,A0
        LEA       MapTestTable(PC),A1
        MOVE.W    maptesttablesize(PC),D0       ; the number of values, less 1
MAPRAMDATATEST.mwlp2:
        MOVEQ     #1,D1                         ; the first register
        MOVE.B    0(A1,D0.W),D2
MAPRAMDATATEST.mwlp1:
        MOVE.B    D2,0(A0,D1.W)
        ADDQ.L    #2,D1                         ; the next odd address
        CMPI.B    #$1F,D1
        BLE.S     MAPRAMDATATEST.mwlp1
        MOVEQ     #1,D1                         ; the first register again
MAPRAMDATATEST.mrdlp1:
        MOVE.B    0(A0,D1.W),D3
        ANDI.B    #7,D3                         ; only 3 bits exist
        CMP.B     D2,D3
        BNE.S     MAPRAMDATATEST.failmapram     ; an error
        ADDQ.L    #2,D1
        CMPI.B    #$1F,D1
        BLE.S     MAPRAMDATATEST.mrdlp1
        DBF       D0,MAPRAMDATATEST.mwlp2       ; the next value
        BRA.S     MAPRAMDATATEST.passmap
MAPRAMDATATEST.failmapram:
        MOVE.B    #$10,D0                       ; the shift: 16 bits
        MOVE.B    D1,D6                         ; the offset
        ASL.L     D0,D6
        MOVE.B    D2,D6
        ASL.W     #8,D6
        MOVE.B    D3,D6
MAPRAMDATATEST.passmap:
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; MAPRAMUNIQTEST                                                                            $00215A
;
; Tests if each register of the address mapper is a separate one. It writes a different value to
; each of 8 registers, and the same values in the other order to the other 8. Then it reads them
; all. It does this from the first register up, and then from the last one down. The test does not
; put the old values back. This is test $81 of the Test Manager. The start does not do it.
;
; In:    D6.L  0
;        A6    the return address. The code uses no stack
; Out:   D6.L  0 = good. If not: the offset of the register in the high word, then the value that
;              was written, then the value that was read
; Uses:  D0, D1, D3, D6, A0-A3
; Apple: OS/StartMgr/USTNonCritTsts.a:434-479
;---------------------------------------------------------------------------------------------------
MAPRAMUNIQTEST:
        LEA       MapperBase,A0
        LEA       MAPRAMUNIQTEST.MapTestTab2(PC),A1
        MOVEA.L   A1,A2
        MOVEQ     #1,D1                         ; the first register
MAPRAMUNIQTEST.wlpf:
        MOVE.B    (A1)+,0(A0,D1.W)
        ADDQ.L    #2,D1
        CMPI.B    #$1F,D1
        BLE.S     MAPRAMUNIQTEST.wlpf
        LEA       MAPRAMUNIQTEST.rd1(PC),A3     ; .rdfwd returns through A3
        BRA.S     MAPRAMUNIQTEST.rdfwd
MAPRAMUNIQTEST.rd1:
        TST.L     D6
        BNE.S     MAPRAMUNIQTEST.mapuniqfail    ; an error
        LEA       SCCResetA(PC),A1              ; the end of the 16 values
        MOVEQ     #$1F,D1                       ; the last register
MAPRAMUNIQTEST.wlpr:
        MOVE.B    -(A1),0(A0,D1.W)              ; again, from the last register down
        SUBQ.L    #2,D1
        BPL.S     MAPRAMUNIQTEST.wlpr
        LEA       MAPRAMUNIQTEST.mapuniqfail(PC),A3
        BRA.S     MAPRAMUNIQTEST.rdfwd
MAPRAMUNIQTEST.mapuniqfail:
        JMP       (A6)                          ; return, also without an error
        ; Compare all registers with the values.
MAPRAMUNIQTEST.rdfwd:
        MOVEQ     #1,D1                         ; the first register
        MOVEA.L   A2,A1
MAPRAMUNIQTEST.rdfwd1:
        MOVE.B    0(A0,D1.W),D3
        ANDI.B    #7,D3                         ; only 3 bits exist
        CMP.B     (A1)+,D3
        BNE.S     MAPRAMUNIQTEST.failrd
        ADDQ.L    #2,D1
        CMPI.B    #$1F,D1
        BLE.S     MAPRAMUNIQTEST.rdfwd1
        BRA.S     MAPRAMUNIQTEST.passrd
MAPRAMUNIQTEST.failrd:
        MOVE.B    #$10,D0                       ; the shift: 16 bits
        MOVE.B    D1,D6                         ; the offset
        ASL.L     D0,D6
        MOVE.B    -(A1),D6                      ; the value of this register
        ASL.W     #8,D6
        MOVE.B    D3,D6
MAPRAMUNIQTEST.passrd:
        JMP       (A3)
MapTestTable:
        ; The values for MAPRAMDATATEST. It starts with the last one.
        DC.B      7,0,1,2,4,6,5,3
maptesttablesize: DC.W 7                        ; the number of values, less 1
        ; The values for MAPRAMUNIQTEST, one for each register.
MAPRAMUNIQTEST.MapTestTab2:
        DC.B     0,1,2,3,4,5,6,7
        DC.B      7,6,5,4,3,2,1,0

;---------------------------------------------------------------------------------------------------
; SCCResetA                                                                                 $0021D8
;
; Resets the SCC. First it selects the usual clock for channel A in the VIA. All tests of the SCC
; start and end with this.
;
; In:    none
; Out:   A0.L  the address to write to the control register of channel A
;        A1.L  the address to read it
; Uses:  D0, D2, A0-A2
; Name:  ours. Apple: USTNonCritTsts.a:613 (GetSCCVIABases) and 1174 (ResetTbl)
;---------------------------------------------------------------------------------------------------
SCCResetA:
        MOVEA.L   #$F70000,A0                   ; the VIA
        BSET      #vSync,vBufB(A0)              ; 1 = not the clock of an external modem
        BSET      #vSync,vDIRB(A0)              ; the line is an output
        MOVEA.L   #$FD8000,A0
        MOVEA.L   #$FD0000,A1
        ADDQ.W    #aCtl,A0
        ADDQ.W    #aCtl,A1
        LEA       ResetTbl_NonCrit(PC),A2
        BSR.S     writescc_NonCrit
        RTS

;---------------------------------------------------------------------------------------------------
; Restore_NonCrit                                                                           $002200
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
; writescc_NonCrit                                                                          $002214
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
; scclp                                                                                     $002222
;
; Sends the 255 bytes from $FE to 0 through one channel of the SCC. The chip is in loopback mode: it
; receives the bytes that it sends.
;
; The first instruction has a fault. It reads a number for the delay from the RAM at $1A00. In
; Apple's later source the number is a constant, thus there is no # here. StartTest1 calls this test
; before the full RAM test, thus the word has an old value, and the delay is 1 to 65,536 passes of
; the loop.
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
; SCCLoopTest                                                                               $00229A
;
; Test $85 of the Test Manager, which StartTest1 calls at each start: the loopback test of channel A
; and then channel B.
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
        BSR.W     SCCResetA
        MOVE.W    (SP)+,SR
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; regLoop                                                                                   $0022E4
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
; SCCRegTest                                                                                $002322
;
; Test $84 of the Test Manager, which StartTest1 calls at each start: the registers that a program
; can write and read. These are 2, 12, 13 and 15 in each channel.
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
        BSR.W     SCCResetA                     ; also from channel B
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; SCCTimerTest                                                                              $00235A
;
; Test $86 of the Test Manager, which StartTest1 calls at each start: the timer of the SCC. The baud
; rate generator counts from $FFFF to 0 and makes an interrupt. The test measures the time from the
; first interrupt to the second one with the loop counter D0.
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
; LocalSCCInt                                                                               $0023CA
;
; The interrupt routine of SCCTimerTest. It counts the interrupts of the timer in D1. D2 and D3 keep
; the loop counter of the last interrupt and of the first one.
;
; In:    D0.L  the loop counter of SCCTimerTest
;        D1.W  the number of interrupts before this one, less 1
; Out:   D1.W  one more
;        D2.L  the counter now. D3.L = the counter at the first interrupt
; Uses:  D1-D3, A0. The test does not use A0 after it permits the interrupts
;---------------------------------------------------------------------------------------------------
LocalSCCInt:
        MOVEA.L   #$FD8000,A0
        MOVE.B    #$10,aCtl(A0)                 ; command: reset the interrupts of channel A
        MOVE.B    #$10,(A0)                     ; the same for channel B
        MOVE.L    D0,D2
        TST.W     D1
        BPL.S     LocalSCCInt.notFirst
        MOVE.L    D2,D3                         ; the first interrupt
LocalSCCInt.notFirst:
        ADDQ.W    #1,D1
        MOVE.L    A0,-(SP)
        LEA       $F70000,A0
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
; VIATest                                                                                   $002444
;
; Tests timer 1, timer 2 and the 60 Hz interrupt of the VIA. The test starts the 2 timers and waits
; for 10 interrupts of the 60 Hz signal, 166 ms. LocalVIA1Int counts the interrupts. In part 1, timer
; 1 starts again after each period, and there must be 128 to 207 of its interrupts. In part 2 it
; gives only one interrupt. Timer 2 gives one interrupt in each part.
;
; In:    A6 is the return address. The code uses the stack only for the vector and the interrupts
; Out:   D6.L is 0, or the step that failed:
;        1, 10   no 60 Hz interrupt
;        2       not 10 interrupts of the 60 Hz signal
;        3, 11   no interrupt of timer 1
;        4, 5    too few or too many interrupts of timer 1
;        6, 13   no interrupt of timer 2
;        7, 14   more than one interrupt of timer 2
;        8       timer 1 stops at 0
;        9, 15   timer 2 stops at 0
;        12      more than one interrupt of timer 1
; Uses:  D0, D2-D6, A0, A2. SR = $2300: only the programmer's switch can interrupt
; Apple: OS/StartMgr/USTNonCritTsts.a:1229-1382
;---------------------------------------------------------------------------------------------------
VIATest:
        MOVEA.W   #AutoInt1,A2                  ; the interrupt vector of the VIA
        MOVE.L    (A2),-(SP)
        LEA       LocalVIA1Int(PC),A0
        MOVE.L    A0,(A2)
        MOVEQ     #0,D6                         ; no error
        MOVEA.L   #$F70000,A0
        ANDI.B    #$1F,vACR(A0)                 ; the 2 timers give one interrupt
        ORI.B     #$40,vACR(A0)                 ; but timer 1 starts again after each period
        MOVE.B    #(1<<ifT1)+(1<<ifT2)+(1<<ifCA1),vIFR(A0) ; clear old interrupts
        MOVE.B    #$80+(1<<ifT1)+(1<<ifT2)+(1<<ifCA1),vIER(A0) ; the 3 interrupts on
        MOVEQ     #0,D3                         ; interrupts of the 60 Hz signal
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
        MOVEA.L   #$F70000,A0
        MOVE.B    #(1<<ifT1)+(1<<ifT2),vIER(A0) ; the interrupts of the timers off
        MOVE.W    #$2300,SR
        MOVEA.W   #AutoInt1,A2
        MOVE.L    (SP)+,(A2)
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; LocalVIA1Int                                                                              $00259A
;
; The interrupt routine of VIATest. One interrupt can have more than one source, thus it looks at
; all 3 bits.
;
; Out:   D3.W  one more for the 60 Hz signal
;        D4.W  one more for timer 1
;        D5.W  one more for timer 2
; Uses:  D2-D5, A0. VIATest has the same value in A0
;---------------------------------------------------------------------------------------------------
LocalVIA1Int:
        MOVEA.L   #$F70000,A0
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
; TestSCSI                                                                                  $0025C2
;
; Tests the lines of the SCSI chip. The test sets one line at a time in the command register. It
; reads the bit back there, and in one of the 2 status registers. This is test $88 of the Test
; Manager. The start does not do it.
;
; In:    A6 is the return address
; Out:   D6.L is 0, or the step that failed. An odd step reads the command register, an even step a
;        status register:
;        1, 2   RST, the reset
;        3, 4   ACK
;        5, 6   BSY
;        7, 8   SEL
;        9, 10  ATN
; Uses:  D0, D1, D6, A0, A1
; Apple: OS/StartMgr/USTNonCritTsts.a:1444-1528
;---------------------------------------------------------------------------------------------------
TestSCSI:
        MOVEA.L   #$F90000,A0                   ; the address to read
        MOVEA.L   #$F90001,A1                   ; the address to write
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
        LEA       $F70000,A0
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
; TESTASC                                                                                   $0026A6
;
; Tests the registers of the sound chip: 1 to 5 and 7. It writes each value of a list and reads it
; back. Register 6, the volume, first tells which of 2 versions of the chip is there: the new
; version does not keep the 3 bits of the value $1C. The 2 versions have different lists.
;
; In:    A6    the return address
; Out:   D6.L  0, or the number of the register that is bad
; Uses:  D6
; Apple: OS/StartMgr/USTNonCritTsts.a:1529-1632 (a later form)
;---------------------------------------------------------------------------------------------------
TESTASC:
        MOVEM.L   D0-D5/A0-SP,-(SP)
        MOVE.W    SR,-(SP)
        MOVE.W    #$2700,SR                     ; no interrupts
        MOVEQ     #0,D6                         ; no error
        MOVEQ     #0,D5
        MOVEQ     #0,D4
        LEA       SndBase,A0
        LEA       sndrnold(PC),A2               ; the lists for the old version
        LEA       sndrdold(PC),A3
        MOVE.B    #$1C,chipVolume(A0)
        MOVE.B    chipVolume(A0),D0
        ANDI.B    #$1C,D0
        BNE.S     TESTASC.haveLists             ; the bits are there: the old version
        LEA       sndrnnew(PC),A2               ; the lists for the new version
        LEA       sndrdnew(PC),A3
TESTASC.haveLists:
        MOVEQ     #0,D0
        ADDA.W    #$800,A0                      ; A0 = register 0
TESTASC.next:
        MOVE.B    (A2)+,D0                      ; the number of the register
        BEQ.S     TESTASC.end                   ; the end of the list
        MOVE.B    (A3)+,D4                      ; the value
        MOVE.B    D4,0(A0,D0.W)
        MOVE.B    0(A0,D0.W),D5
        CMPI.B    #2,D0
        BNE.S     TESTASC.compare
        ANDI.B    #$7F,D5                       ; register 2: bit 7 is not a bit of the test
TESTASC.compare:
        CMP.B     D4,D5
        BNE.S     TESTASC.bad                   ; not the same
        BRA.S     TESTASC.next
TESTASC.bad:
        MOVE.W    D0,D6                         ; the number of the register
TESTASC.end:
        BSR.S     snd_reg_init                  ; the values of the registers after the test
        MOVE.W    (SP)+,SR
        MOVEM.L   (SP)+,D0-D5/A0-SP
        JMP       (A6)

;---------------------------------------------------------------------------------------------------
; snd_reg_init                                                                              $00270C
;
; Has the purpose to stop the sound and to clear the registers of the sound chip after TESTASC. But
; A0 already has the address of register 0, and the offsets here are from the start of the chip.
; Thus the writes go $800 bytes too high, to $FB1001 and up, and the registers keep the last values
; of the test.
;
; In:    A0    $FB0800, the address of register 0. The code needs $FB0000
; Out:   none
; Uses:  none
; Name:  Apple, USTNonCritTsts.a:1760
;---------------------------------------------------------------------------------------------------
snd_reg_init:
        ; The comments beside the code tell the purpose. With the address in A0 here, no instruction
        ; gets to its register.
        MOVE.B    #chipModeFifo,chipMode(A0)
        CLR.B     chipControl(A0)               ; one channel
        MOVE.B    #$80,chipFifoCtl(A0)          ; bit 7 to 1 and back to 0: empty the queue of samples
        CLR.B     chipFifoCtl(A0)
        TST.B     $804(A0)                      ; clears the interrupt
        CLR.B     chipOneShot(A0)
        CLR.B     chipVolume(A0)                ; no volume
        CLR.B     chipClock(A0)                 ; 22,255 samples each second
        CLR.B     $80F(A0)                      ; the test register: no test (ascTestReg, USTNonCritTsts.a:1776)
        RTS
sndrnnew:
        ; The lists for the new version of the chip: the registers, then the values.
        DC.B      1,1,1,1                       ; register 1, 4 times
        DC.B      2,2,2,2,2,2,2,2,2,2,2,2,2     ; register 2, 13 times
        DC.B      3,3,3                         ; register 3, 3 times
        DC.B      4,4,4,4,4,4                   ; register 4, 6 times
        DC.B      5,5,5,5,5,5,5,5,5,5,5,5       ; register 5, 12 times
        DC.B      7,7,7,7                       ; register 7, 4 times
        DC.B      0                             ; the end of the list
        DC.B      0                             ; makes the length even
sndrdnew:
        DC.B      $00,$01,$02,$00               ; for register 1
        DC.B      $00,$01,$02,$04,$08,$10,$1E,$1D,$1B,$17,$0F,$1F,$00 ; for register 2
        DC.B      $00,$80,$00                   ; for register 3
        DC.B      $00,$01,$02,$04,$08,$00       ; for register 4
        DC.B      $00,$80,$01,$02,$04,$08,$07,$0B,$0D,$0E,$0F,$00 ; for register 5
        DC.B      $00,$02,$03,$00               ; for register 7
sndrnold:
        DC.B      1,1,1,1                       ; register 1, 4 times
        DC.B      2,2,2,2,2                     ; register 2, 5 times
        DC.B      3,3,3,3,3,3,3,3,3             ; register 3, 9 times
        DC.B      4,4,4,4,4,4                   ; register 4, 6 times
        DC.B      5,5,5,5,5,5,5,5,5,5,5,5       ; register 5, 12 times
        DC.B      7,7,7,7                       ; register 7, 4 times
        DC.B      0                             ; the end of the list
        DC.B      0                             ; makes the length even
sndrdold:
        DC.B      $00,$01,$02,$00               ; for register 1
        DC.B      $00,$01,$02,$03,$00           ; for register 2
        DC.B      $00,$01,$02,$80,$03,$81,$82,$83,$00 ; for register 3
        DC.B      $00,$01,$02,$04,$08,$00       ; for register 4
        DC.B      $00,$80,$01,$02,$04,$08,$07,$0B,$0D,$0E,$0F,$00 ; for register 5
        DC.B      $00,$02,$03,$00               ; for register 7

;---------------------------------------------------------------------------------------------------
; PramTest                                                                                  $0027DE
;
; The place of a test of the parameter RAM. This ROM has no such test. The minor code -1 tells
; NCERRORHANDLER to keep no error. The Test Manager does not know this value and shows it as an
; error.
;
; In:    A6    the return address
; Out:   D6.L  -1
; Uses:  D6
;---------------------------------------------------------------------------------------------------
PramTest:
        MOVEQ     #-1,D6
        JMP       (A6)
