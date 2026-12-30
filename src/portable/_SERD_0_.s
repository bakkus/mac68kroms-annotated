; _SERD_0_.s
; SERD 0: the serial drivers .AIn, .AOut, .BIn, .BOut
; $030C74-$03162C
;
; These drivers send and receive bytes through the 2 channels of the SCC chip. Port A is the modem
; port, and port B is the printer port. Each port has an input driver and an output driver. At the
; start, InitIOMgr calls this resource. SerInstall then makes a DCE for each of the 4
; drivers, with the reference numbers -6 to -9. It does not open them. The Device Manager is in
; IOCORE.s, with the DCE and the queue of requests.
;
; OPEN AND CLOSE. The output driver does the work for the 2 drivers of a port. OpenInstall makes the
; variables, puts the interrupt handlers into the tables, and sets up the chip. The open routine of
; an input driver only gets the port and keeps the address of its DCE. The close routine of an input
; driver has no work. Thus a program must open the 2 drivers. If the output driver is not open, the
; read, status and control calls give an error, but KillIO does not.
;
; A port is for the serial driver or for AppleTalk. ChkAConfig and ChkBConfig examine SPConfig, the
; configuration, and then PortAUse and PortBUse, the use at this time.
;
; POWER. The chip has no clock when no port is in use. The driver that gets a free port calls
; _SerialPower (POWERMNGR.s). This switches on the clock of the SCC and the supply of -5 V. The port
; also gets the driver chips of the connectors, or the modem in the machine. It gets the modem if
; that is for this port and a flag in the parameter RAM does not prevent it. The close routine of
; the output driver calls _SerialPower again, to switch the port off.
;
; SLEEP. The variables of each port have an element of the sleep queue (svSleepQ). For a request to
; sleep, SerialSleepOK says no, if the port does not use the modem in the machine. With the modem,
; the answer is yes if the modem is on the hook and the other port is free. For a demand, SleepB
; switches the port off, and after sleep it switches it on. It has no work for the value 6
; (SleepNow), and it does not set up the SCC again.
;
; VARIABLES. Each port has a block of 152 bytes, which is in A2 in most routines. Its fields have
; names that start with sv. In low memory there are 2 addresses for each port:
;
;     SerialVars   port A: the block, and at 4 bytes after it the DCE of .AIn
;     ABusVars     port B: the block. ABusDCE has the DCE of .BIn. AppleTalk uses ABusVars for its
;                  own variables when it has the port
;
; The code for the 2 ports is the same. Only the entries are different, for example AOutPrime and
; BOutPrime. They get the address of the block and then go to the same code.
;
; INTERRUPTS. The SCC has level 2. SCCDispatch in IntHnd.s finds the channel and the cause, and
; calls a handler from the table Lvl2DT. OpenInstall puts 3 handlers for the port into this table:
; transmit, receive and special condition (an input error). A change of the CTS line or a break goes
; through the table ExtStsDT to ExtIntHnd. The close routine of the output driver puts the initial
; handlers back.
;
; HOW A WRITE WORKS. ABOutPrime sets svWriteCmd and sends the first byte. When the chip can accept
; one more byte, it causes an interrupt, and TXIntHnd goes to SerSendNext. This routine gets each
; byte of the request through JFetch. When the last byte is in the chip, SerIODone tells the Device
; Manager that the request is complete.
;
; HOW A READ WORKS. The chip causes an interrupt for each input byte, also if there is no request.
; RXIntHnd gets the byte, and StashIt puts it into the input buffer, a ring. ABInPrime takes the
; bytes of the buffer for its request. If they are not sufficient, it sets svReadCmd. StashIt then
; gives each new byte directly to the request. The buffer of the driver has 64 bytes, and a program
; can give a larger one (SerSetBuf).
;
; FLOW CONTROL. The other side can stop the output with the character XOff or with the CTS line.
; Then svXOFFlag or svCTSFlag is $FF, and the request waits. ContOut1 starts it again. The driver
; can stop the other side with XOff or with the DTR line. It does this when less than 1/4 of the
; buffer is free. The other side can send again when a maximum of 1/4 of the buffer has data. After
; an open, only the CTS line has an effect. A program selects the others with control calls 10 and
; 14.
;
; CONTROL CALLS. SerCtlTable has the routines for the calls 8 to 27. Call 15 gives an error. The
; configuration word of SerReset has the speed, the data bits, the stop bits and the parity.
; ToInitSCC makes the values for the chip from it, and InitSCC1 writes them, in the order of
; initData.
;
; THE SPEED. The chip divides its clock of 3.672 MHz by 32 times (constant + 2). The low 10 bits of
; the configuration word are this constant. Control call 13 gives the speed as a number, and
; CtlSetSpd calculates the constant.
;
; DISK ACCESS. The disk driver holds the interrupts off for each sector of a floppy disk, and reads
; the bytes of port A from the chip itself. Bit 7 of register B of the VIA is 0 when the chip has a
; byte. The disk driver gives the bytes to PollDtaIn, through PollProc. .MPP does the same while it
; sends or receives a frame. Port B has no such routine.
;
; THE PATCH HOOK. At 6 places, the code calls the trap $A0BE, _AsyncPatch, through vAsyncPatch. The
; routine in the ROM is empty (SYSUTIL.s). A patch can look at the return address, and replace one
; part of the driver.
;
; FAULTS. AInOpen, BOutOpen, BOutClose, BControl, CtlSetSpd, CtlResetChan and ExtAIntHnd have
; faults.

        DC.L      $C00009B8,$0000009C

;---------------------------------------------------------------------------------------------------
; _SERD_0_                                                                                  $030C7C
;
; The start of resource 'SERD' 0. InitIOMgr calls it at the start of the machine. It makes a DCE for
; each of the 4 serial drivers, with the reference numbers -6 to -9. It does not open them.
;
; In:    none
; Out:   none
; Uses:  D0, D3, A0, A1
;---------------------------------------------------------------------------------------------------
_SERD_0_:
        BRA.S     SerInstall
        DC.W      0                             ; flags
        DC.B      $53,$45,$52,$44,$00,$00,$00,$03 ; 'SERD', the ID 0 and version 3
SerInstall:
        ; The loop takes these addresses from the stack in the opposite order: .AIn first.
        PEA       _SERD_0_.AsyncBOut(PC)
        PEA       _SERD_0_.AsyncBIn(PC)
        PEA       _SERD_0_.AsyncAOut(PC)
        PEA       _SERD_0_.AsyncAIn(PC)
        MOVEQ     #-uAIn-1,D3                   ; the reference number of .AIn
_SERD_0_.next:
        MOVE.W    D3,D0
        _DrvrInstall +$500                      ; _DrvrInstall ,LOCK: make a DCE, low in the heap. Bit 8 of the trap word lets A0 come back
        _HLock                                  ; A0 = the handle of the DCE
        MOVEA.L   (A0),A0
        MOVEA.L   (SP)+,A1                      ; the address of the next driver
        MOVE.L    A1,(A0)+                      ; dCtlDriver: an address, not a handle, because the driver is in ROM
        MOVE.W    (A1),(A0)+                    ; dCtlFlags, from the first word of the driver
        MOVE.W    #3,(A0)                       ; dCtlQueue: version 3
        SUBQ.W    #1,D3                         ; the next driver
        CMPI.W    #-9,D3
        BGE.S     _SERD_0_.next
        RTS
_SERD_0_.AsyncAIn:
        DC.W      1<<14+1<<11+1<<10+1<<8        ; locked, does status, control and read calls
        DC.W      0,0,0                         ; no periodic call, no events, no menu
        DC.W      AInOpen-_SERD_0_.AsyncAIn,AInPrime-_SERD_0_.AsyncAIn,AControl-_SERD_0_.AsyncAIn,AStatus-_SERD_0_.AsyncAIn,AInClose-_SERD_0_.AsyncAIn
        DC.B      4,'.AIn'
        DC.B      ' '
_SERD_0_.AsyncAOut:
        DC.W      1<<14+1<<11+1<<10+1<<9        ; locked, does status, control and write calls
        DC.W      0,0,0                         ; no periodic call, no events, no menu
        DC.W      AOutOpen-_SERD_0_.AsyncAOut,AOutPrime-_SERD_0_.AsyncAOut,AControl-_SERD_0_.AsyncAOut,AStatus-_SERD_0_.AsyncAOut,AOutClose-_SERD_0_.AsyncAOut
        DC.B      5,'.AOut'
_SERD_0_.AsyncBIn:
        DC.W      1<<14+1<<11+1<<10+1<<8        ; locked, does status, control and read calls
        DC.W      0,0,0                         ; no periodic call, no events, no menu
        DC.W      BInOpen-_SERD_0_.AsyncBIn,BInPrime-_SERD_0_.AsyncBIn,BControl-_SERD_0_.AsyncBIn,BStatus-_SERD_0_.AsyncBIn,AInClose-_SERD_0_.AsyncBIn
        DC.B      4,'.BIn'
        DC.B      ' '
_SERD_0_.AsyncBOut:
        DC.W      1<<14+1<<11+1<<10+1<<9        ; locked, does status, control and write calls
        DC.W      0,0,0                         ; no periodic call, no events, no menu
        DC.W      BOutOpen-_SERD_0_.AsyncBOut,BOutPrime-_SERD_0_.AsyncBOut,BControl-_SERD_0_.AsyncBOut,BStatus-_SERD_0_.AsyncBOut,BOutClose-_SERD_0_.AsyncBOut
        DC.B      5,'.BOut'

;---------------------------------------------------------------------------------------------------
; AInOpen                                                                                   $030D16
;
; The open routine of .AIn. It gets the port and keeps the address of the
; DCE. AOutOpen does the work, thus a program must open the 2 drivers.
;
; Name:  Apple, PatchSEROM.a:3198
; In:    A1.L  DCE of .AIn
; Out:   D0.W  0, portInUse or portNotCf
; Uses:  D0-D4
;---------------------------------------------------------------------------------------------------
AInOpen:
        BSR.S     ChkAConfig                    ; an error returns from here to the caller of AInOpen
        MOVE.L    A1,SerialVars+4               ; the address of the input DCE for port A
        BRA.S     SerInOpened

;---------------------------------------------------------------------------------------------------
; BInOpen                                                                                   $030D1E
;
; The open routine of .BIn. It does the same as AInOpen, for port B.
;
; Name:  Apple, PatchSEROM.a:3210
; In:    A1.L  DCE of .BIn
; Out:   D0.W  0, portInUse or portNotCf
; Uses:  D0-D4
;---------------------------------------------------------------------------------------------------
BInOpen:
        BSR.S     ChkBConfig                    ; an error returns from here to the caller of BInOpen
        MOVE.L    A1,ABusDCE
SerInOpened:
        MOVE.B    #3,dCtlQueue+1(A1)            ; version 3
        MOVEQ     #0,D0                         ; no error
        RTS

;---------------------------------------------------------------------------------------------------
; ChkAConfig                                                                                $030D2E
;
; Makes sure that the serial driver can use port A, and gets the port. It shares the code of
; ChkBConfig. D1 and D2 select the half of the 2 variables that is for port A.
;
; Name:  Apple, ROM_ChkAConfig in PatchPlusROM.a:5029
; In:    (SP)  return address, and 4(SP) the return address of the open routine
; Out:   as ChkBConfig
; Uses:  D0-D4
;---------------------------------------------------------------------------------------------------
ChkAConfig:
        MOVEQ     #4,D1                         ; port A is in the high 4 bits of SPConfig
        MOVEQ     #8,D2                         ; and in the high byte of the word PortAUse
        BRA.S     ChkConfig

;---------------------------------------------------------------------------------------------------
; ChkBConfig                                                                                $030D34
;
; Makes sure that the serial driver can use port B, and gets the port. The configuration in
; parameter RAM must give the port to the serial driver or to no one. If the port was free, the
; routine also switches its power on. After an error, it removes its return address and goes back
; directly to the caller of the open routine.
;
; Name:  Apple, ROM_ChkBConfig in PatchPlusROM.a:5034
; In:    (SP)  return address, and 4(SP) the return address of the open routine
; Out:   D0.W  only for an error: portNotCf (the port has a different use) or portInUse (AppleTalk
;              has it now)
; Uses:  D0-D4
;---------------------------------------------------------------------------------------------------
ChkBConfig:
        MOVEQ     #0,D1
        MOVEQ     #0,D2
ChkConfig:
        ; The name is in a comment of Apple (PatchSEROM.a:3511).
        ; A call through the trap table. The routine of the ROM is empty. A patch can look
        ; at the return address to see which part of the driver calls, and can replace that part
        ; (PatchPortableROM.a:2245-2278).
        PEA       ChkBConfig.configured(PC)
        MOVE.L    vAsyncPatch,-(SP)
        RTS
ChkBConfig.configured:
        MOVE.B    SPConfig,D0                   ; the use of the 2 ports, 4 bits each
        LSR.B     D1,D0
        ANDI.B    #$F,D0                        ; only the bits for this port
        BEQ.S     ChkBConfig.allowed            ; useFree: no fixed use
        SUBQ.B    #useAsync,D0
        BEQ.S     ChkBConfig.allowed            ; the serial driver can have it
        MOVEQ     #portNotCf,D0
ChkBConfig.error:
        ADDQ.W    #4,SP                         ; remove the return address: end the open routine also
        RTS
ChkBConfig.allowed:
        MOVE.W    PortAUse,D0                   ; the use of port A (high byte) and port B (low byte) now
        ROR.W     D2,D0                         ; this port goes into the low byte
        BCLR      #7,D0                         ; bit 7 = 1: the port is free
        BNE.S     ChkBConfig.power
        EORI.B    #useAsync,D0                  ; in use: by the serial driver?
        BEQ.S     ChkBConfig.exit               ; yes: one of its 2 drivers got the port before
        MOVEQ     #portInUse,D0
        BRA.S     ChkBConfig.error
ChkBConfig.power:
        MOVE.W    D0,-(SP)
        MOVE.W    D1,D0                         ; 4 = port A, 0 = port B. Bit 7 = 0: on
        _SerialPower                            ; the modem in the machine gets the power if it is there, is for this port, and the parameter RAM permits it
        MOVE.W    (SP)+,D0                      ; the result of the trap is always 0
        MOVE.B    #useAsync,D0                  ; bit 7 = 0: in use
        ROR.W     D2,D0                         ; back to the initial position: 2 times 8 bits, or 2 times 0
        MOVE.W    D0,PortAUse
ChkBConfig.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; AOutOpen                                                                                  $030D82
;
; The open routine of .AOut. It gives the values for port A to OpenInstall, which has the remaining
; part of the routine.
;
; Name:  Apple, PatchPlusROM.a:5315
; In:    A1.L  DCE of .AOut
; Out:   D0.W  0 or an error
; Uses:  D0-D4, A0, A2-A4
; Apple: Patches/PatchPlusROM.a:5315-5334
;---------------------------------------------------------------------------------------------------
AOutOpen:
        BSR.S     ChkAConfig                    ; an error returns from here to the caller of AOutOpen
        LEA       SerialVars,A2
        PEA       SleepA(PC)                    ; for _SleepQInstall
        PEA       PollDtaIn(PC)                 ; for PollProc: it gets the input while a disk driver has the processor
        PEA       SCAIntHnd(PC)                 ; special condition (an input error)
        PEA       RAIntHnd(PC)                  ; receive
        PEA       TAIntHnd(PC)                  ; transmit
        PEA       Lvl2DT+16                     ; the 4 handlers of channel A
        PEA       ExtAIntHnd(PC)                ; external/status
        PEA       ExtStsDT+8                    ; the place for the external/status handler
        MOVEQ     #SCCARWOFF,D1                 ; the registers of channel A are 2 bytes higher
        MOVEQ     #-9,D2                        ; SCC register 1: its request pin shows that an input byte is there
        MOVEQ     #-$7E,D3                      ; $82 for SCC register 9: reset channel A
        MOVE.W    SPPortA,D4                    ; the configuration from parameter RAM
        BRA.S     OpenInstall

;---------------------------------------------------------------------------------------------------
; BOutOpen                                                                                  $030DB4
;
; The open routine of .BOut, and the remaining part of AOutOpen. It makes the variables of the port,
; puts its interrupt handlers into the tables, and sets up the SCC.
;
; Name:  Apple, PatchPlusROM.a:5336
; In:    A1.L  DCE of the output driver
; Out:   D0.W  0 or an error
; Uses:  D0-D4, A0, A2-A4
; Apple: Patches/PatchPlusROM.a:5337-5427
;---------------------------------------------------------------------------------------------------
BOutOpen:
        BSR.W     ChkBConfig                    ; an error returns from here to the caller of BOutOpen
        LEA       ABusVars,A2
        PEA       SleepB(PC)                    ; for _SleepQInstall
        CLR.L     -(SP)                         ; no poll routine: the disk drivers read only port A
        PEA       SCBIntHnd(PC)
        PEA       RBIntHnd(PC)
        PEA       TBIntHnd(PC)
        PEA       Lvl2DT                        ; the 4 handlers of channel B
        PEA       ExtBIntHnd(PC)
        PEA       ExtStsDT
        MOVEQ     #SCCBRWOFF,D1                 ; the registers of channel B have no offset
        MOVEQ     #$17,D2                       ; SCC register 1: the request pin has no function
        MOVEQ     #$42,D3                       ; $42 for SCC register 9: reset channel B
        MOVE.W    SPPortB,D4
OpenInstall:
        ; Step 1: get 152 bytes for the variables. If there is no memory, the port stays marked as
        ;         in use, and its power stays on. AppleTalk cannot use it then.
        MOVEQ     #svSizeHc/2,D0
        ADD.L     D0,D0                         ; the size in words, 2 times: one MOVEQ cannot hold 152
        _ResrvMem +$400                         ; _ResrvMem ,SYS: space low in the heap, because the block stays locked
        MOVEQ     #svSizeHc/2,D0
        ADD.L     D0,D0
        _NewHandle +$600                        ; _NewHandle ,SYS,CLEAR
        BEQ.S     BOutOpen.gotMem
        ADDA.W    #8*4,SP                       ; no memory: remove the 8 addresses. D0 = the error
        RTS
BOutOpen.gotMem:
        MOVE.L    A0,dCtlStorage(A1)            ; the DCE keeps the handle
        MOVE.B    #3,dCtlQueue+1(A1)            ; version 3
        MOVE.L    (A0),(A2)                     ; SerialVars or ABusVars = the address of the variables
        MOVEA.L   (A0),A2                       ; A2 = the variables, from here to the end of the driver
        _HLock
        ; Step 2: put the interrupt handlers into the tables, and keep the old ones for the close
        ; routine.
        LEA       svSaveExInt(A2),A3
        MOVEA.L   (SP)+,A0                      ; the external/status entry
        MOVE.L    (A0),(A3)+                    ; keep the handler that was there
        MOVE.L    (SP)+,(A0)                    ; the new one
        MOVEA.L   (SP)+,A0                      ; the 4 handlers in Lvl2DT
        MOVE.L    (A0),(A3)+                    ; transmit
        MOVE.L    (SP)+,(A0)+
        ADDQ.W    #4,A0                         ; the entry for external/status stays: the ROM handler there calls through ExtStsDT
        MOVE.L    (A0),(A3)+                    ; receive
        MOVE.L    (SP)+,(A0)+
        MOVE.L    (A0),(A3)+                    ; special condition
        MOVE.L    (SP)+,(A0)+
        MOVE.L    (SP)+,D0                      ; the poll routine
        BEQ.S     BOutOpen.sleepQ               ; port B has none
        MOVE.L    D0,PollProc
        ; Add the element of this port to the queue. It is the last field of the variables.
BOutOpen.sleepQ:
        LEA       svSleepQ(A2),A0
        MOVE.L    (SP)+,SleepqProc(A0)          ; SleepA or SleepB
        MOVE.W    #slpQType,qType(A0)
        CLR.W     SleepqFlags(A0)
        _SleepQInstall
        ; Step 3: the first values of the variables. All others are 0.
        MOVEA.L   A2,A3
        MOVE.L    A1,(A3)+                      ; svOutDCE
        MOVE.W    D1,(A3)+                      ; svSCCOffset
        BSR.W     InstllLBuf                    ; use the input buffer of 64 bytes
        ST        svOptions(A2)                 ; all input errors stop a read request
        ST        svHWHS(A2)                    ; the CTS line controls the output
        MOVE.B    D3,svSCCReset(A2)
        MOVE.B    D2,svWReqPin(A2)
        ORI.B     #$80,svLastWR5(A2)            ; set the DTR line
        BRA.S     ToInitSCC
MaskTbl:
        ; The mask for an input byte, by bits 10 and 11 of the configuration word.
        DC.B      $1F                           ; 0: 5 data bits
        DC.B      $7F                           ; 1: 7
        DC.B      $3F                           ; 2: 6
        DC.B      $FF                           ; 3: 8
ToInitSCC:
        PEA       BOutOpen.go(PC)
        MOVE.L    vAsyncPatch,-(SP)
        RTS
BOutOpen.go:
        MOVE.W    #-$4000,D0                    ; the stop bits
        AND.W     D4,D0
        BNE.S     BOutOpen.valid
        MOVE.W    #-$33F6,D4                    ; none: the word from the parameter RAM or from call 8 is not correct. Use 9600 baud, 8 data bits, 2 stop bits, no parity
BOutOpen.valid:
        MOVE.W    #$C00,D0
        AND.W     D4,D0
        ROL.W     #6,D0                         ; the data bits become 0 to 3
        MOVE.B    MaskTbl(PC,D0.W),svCharMask(A2)
        ; Make 8 register values. The code rotates the configuration word, and applies a mask and
        ; constant bits.
        LEA       svStopBits(A2),A3             ; the 8 values go here
        LEA       BOutOpen.InitDefs(PC),A4      ; a table with 3 bytes for each value
        MOVEQ     #7,D0
BOutOpen.value:
        MOVE.B    (A4)+,D1                      ; how far to rotate
        MOVE.W    D4,D3
        ROL.W     D1,D3
        AND.B     (A4)+,D3                      ; the bits to keep
        OR.B      (A4)+,D3                      ; the bits that are always 1
        MOVE.B    D3,(A3)+
        DBF       D0,BOutOpen.value
        MOVEQ     #$64,D1
        AND.B     (A3)+,D1                      ; svWReqPin: only the request pin and parity bits, thus no interrupts
        MOVE.B    D1,svWR1AVal(A2)
        MOVE.W    D4,(A3)                       ; svLastSetup
        ; Put the current DTR bit into the new values, thus a change of the speed does not
        ; disconnect a modem.
        MOVE.B    svLastWR5(A2),D0
        ANDI.B    #$80,D0                       ; the DTR bit does not change
        OR.B      D0,svWR5AVal(A2)
        OR.B      D0,svXmitBits(A2)
        MOVE.B    svXmitBits(A2),D0
        MOVE.B    D0,svLastWR5(A2)
        BCLR      #7,D0                         ; the same value without DTR
        MOVE.B    D0,svDTRNegVal(A2)            ; no code in this driver reads it
        BSR.S     InitSCC_SERD
        MOVEQ     #0,D0                         ; no error
        RTS
BOutOpen.InitDefs:
        DC.B      4,$0F,$40                     ; register 4: stop bits and parity, clock = 16 times the speed
        DC.B      0,$00,$00                     ; register 1: the code above replaces it
        DC.B      12,$C0,$00                    ; register 3: data bits of the receiver, receiver off
        DC.B      11,$60,$02                    ; register 5: data bits of the transmitter, RTS on, transmitter off
        DC.B      0,$FF,$00                     ; register 12: speed, low byte
        DC.B      8,$03,$00                     ; register 13: speed, high 2 bits
        DC.B      12,$C0,$01                    ; register 3: receiver on
        DC.B      11,$60,$0A                    ; register 5: RTS on, transmitter on
initData:
        ; The set-up of a channel, in this order: value, register. A register number of $FF means:
        ; the byte
        ; before it is the register, and the value is the next of the 9 bytes from svStopBits.
        DC.B      $02,9                         ; no interrupts from the chip, the chip gives no vector
        DC.B      4,$FF                         ; svStopBits
        DC.B      1,$FF                         ; svWR1AVal
        DC.B      3,$FF                         ; receiver off
        DC.B      5,$FF                         ; svWR5AVal: transmitter off
        DC.B      $00,2                         ; the interrupt vector
        DC.B      $00,10                        ; NRZ code
        DC.B      $50,11                        ; the 2 clocks from the baud rate generator
        DC.B      12,$FF                        ; svBaudLo
        DC.B      13,$FF                        ; svBaudHi
        DC.B      3,$FF                         ; receiver on
        DC.B      5,$FF                         ; svXmitBits: transmitter on
        DC.B      $01,14                        ; baud rate generator on
        DC.B      $A0,15                        ; changes of break and CTS cause interrupts
        DC.B      $10,0                         ; reset the external/status interrupts
        DC.B      $10,0                         ; 2 times, because the chip can keep 2 changes
        DC.B      $01,$FF                       ; svWReqPin, for register 1
        DC.B      $0A,9                         ; interrupts from the chip on

;---------------------------------------------------------------------------------------------------
; SerSCCAddrs                                                                               $030F0E
;
; Gives the 2 addresses of the SCC for a channel.
;
; Name:  ours
; In:    A2.L  the variables of the port
; Out:   A0.L  the address to read the control register
;        A1.L  the address to write the control register
; Uses:  A0, A1
;---------------------------------------------------------------------------------------------------
SerSCCAddrs:
        MOVEM.L   SCCRd,A0-A1                   ; SCCRd and SCCWr
        ADDA.W    svSCCOffset(A2),A0
        ADDA.W    svSCCOffset(A2),A1
        RTS

;---------------------------------------------------------------------------------------------------
; InitSCC_SERD                                                                              $030F1E
;
; Sets up a channel of the SCC with the values in the variables. It goes on into InitSCC1 with the
; table for an open port.
;
; Name:  Apple, PatchSEROM.a:3179 (InitSCC), with the address of this routine in the SE
; In:    A2.L  the variables of the port
; Out:   svCTSFlag(A2)  the state of the CTS line
; Uses:  D0-D2, A3
; Apple: Patches/PatchPlusROM.a:5605-5607
;---------------------------------------------------------------------------------------------------
InitSCC_SERD:
        LEA       initData(PC),A3
        MOVEQ     #$24,D1                       ; the length of the table in bytes

;---------------------------------------------------------------------------------------------------
; InitSCC1                                                                                  $030F24
;
; Writes a table of values to the registers of an SCC channel, and reads the status of the channel.
;
; Name:  Apple, PatchSEROM.a:3191
; In:    A2.L  the variables of the port
;        A3.L  the table: initData or ResetData
;        D1.W  its length in bytes
; Out:   svCTSFlag(A2)  the state of the CTS line
;        SCCASts or SCCBSts  the new status, for the interrupt handler
; Uses:  D0-D2, A3
;---------------------------------------------------------------------------------------------------
InitSCC1:
        PEA       InitSCC1.fromInitSCC(PC)
        MOVE.L    vAsyncPatch,-(SP)             ; a patch can replace A3 and D1 here
        RTS
InitSCC1.fromInitSCC:
        MOVE.W    SR,-(SP)
        MOVEM.L   A0-A2,-(SP)
        BSR.S     SerSCCAddrs
        ORI.W     #hiIntMask,SR                 ; no SCC interrupt between a register number and its value
        MOVE.B    (A0),D2                       ; a read: the next write selects a register
        LEA       svStopBits(A2),A2             ; the values that are not in the table
InitSCC1.next:
        MOVE.W    (A3)+,D0                      ; high byte = value, low byte = register
        TST.B     D0                            ; $FF?
        BPL.S     InitSCC1.write                ; no: the value is in the table
        MOVE.B    (A2)+,D0                      ; the value comes from the variables
        ROR.W     #8,D0                         ; exchange: low byte = register, high byte = value
InitSCC1.write:
        MOVE.B    D0,(A1)                       ; select the register
        ROR.W     #8,D0
        MOVE.B    D0,(A1)                       ; its value
        SUBQ.W    #2,D1
        BGT.S     InitSCC1.next
        MOVE.B    (A0),D2                       ; register 0: the status
        MOVEM.L   (SP)+,A0-A2
        CMPA.L    SerialVars,A2                 ; port A?
        BEQ.S     InitSCC1.portA
        MOVE.B    D2,SCCBSts
        BRA.S     InitSCC1.status
InitSCC1.portA:
        MOVE.B    D2,SCCASts
InitSCC1.status:
        LSL.B     #2,D2                         ; bit 5 (CTS) goes to bit 7
        SMI       svCTSFlag(A2)
        MOVE.W    (SP)+,SR
        RTS

;---------------------------------------------------------------------------------------------------
; SleepA                                                                                    $030F74
;
; The routine for port A in the sleep queue. It continues in SleepB, which has the same work for
; port B.
;
; In:    D0.W  SleepRequest, SleepDemand or SleepWakeUp
; Out:   as SleepB
; Uses:  D0, D3, D4
; Name:  Apple, PatchPortableROM.a:2170 (ROM_SleepA), with this address
;---------------------------------------------------------------------------------------------------
SleepA:
        MOVE.L    D1,-(SP)
        MOVEQ     #4,D1                         ; port A, for _SerialPower and for SerialSleepOK
        BRA.S     SerSleep

;---------------------------------------------------------------------------------------------------
; SleepB                                                                                    $030F7A
;
; The routine for port B in the sleep queue, and the code that both ports share. For a request, it
; calls SerialSleepOK. For a demand, it switches the power of the port off, and after sleep it
; switches it on again. It does not write to the registers of the SCC.
;
; In:    D0.W  SleepRequest, SleepDemand or SleepWakeUp. For other values there is no work
; Out:   D0.L  for a request: 0 = sleep is possible, 5 = no. For the other two: 0
; Uses:  D0, D3, D4
; Name:  Apple, PatchPortableROM.a:2171 (ROM_SleepB), with this address
;---------------------------------------------------------------------------------------------------
SleepB:
        MOVE.L    D1,-(SP)
        MOVEQ     #0,D1                         ; port B
SerSleep:
        CMPI.B    #SleepRequest,D0
        BNE.S     SleepB.notRequest
        BSR.S     SerialSleepOK
        BRA.S     SleepB.exit
SleepB.notRequest:
        CMPI.B    #SleepDemand,D0
        BNE.S     SleepB.notDemand
        MOVE.L    D1,D0
        ORI.B     #$80,D0                       ; bit 7 = 1: power off
        _SerialPower
        BRA.S     SleepB.exit
SleepB.notDemand:
        CMPI.B    #SleepWakeUp,D0
        BNE.S     SleepB.exit
        MOVE.W    D1,D0                         ; bit 7 = 0: power on
        _SerialPower
SleepB.exit:
        MOVE.L    (SP)+,D1
        RTS

;---------------------------------------------------------------------------------------------------
; SerialSleepOK                                                                             $030FA6
;
; Tells if the machine can sleep while the port is open. The connection on the usual connector stops
; in sleep, thus the answer is no for it. The answer is yes only in this case: one of the 2 ports is
; free, and the modem in the machine is on, is on the hook, and is for this port.
;
; In:    D1.L  4 = port A, 0 = port B
; Out:   D0.L  0 = sleep is possible, 5 = no
; Uses:  D0
; Name:  ours
; Doc:   MPW Private.a:457-463, the bits of the modem state
;---------------------------------------------------------------------------------------------------
SerialSleepOK:
        MOVEM.L   D2-D3/A0,-(SP)
        LEA       -spmBlock(SP),SP
        LEA       spmBuffer(SP),A0
        MOVE.L    A0,pmRBuffer(SP)
        MOVE.L    A0,pmSBuffer(SP)
        MOVEQ     #5,D0                         ; no
        MOVE.B    PortAUse,D2                   ; bit 7 = 1: the port is free
        OR.B      PortBUse,D2
        BPL.S     SerialSleepOK.exit            ; the 2 ports are in use
        MOVE.W    #modemRead,(SP)
        CLR.W     pmLength(SP)                  ; no data goes to the chip
        MOVEA.L   SP,A0
        _PMgrOp
        MOVE.B    spmBuffer(SP),D3              ; the state of the modem
        MOVEQ     #5,D0                         ; no, for the tests below
        MOVE.B    D3,D2
        ANDI.B    #$29,D2                       ; the bits modemOnHookBit, modemInstalledBit and modemOnBit
        CMPI.B    #9,D2                         ; it is there, it is on, and it is not off the hook
        BNE.S     SerialSleepOK.exit
        ANDI.B    #2,D3                         ; ModemAorB: 1 = port A
        LSL.B     #1,D3                         ; 4 = port A, 0 = port B
        CMP.B     D1,D3
        BNE.S     SerialSleepOK.exit            ; the modem is for the other port
        MOVEQ     #0,D0                         ; yes
SerialSleepOK.exit:
        LEA       spmBlock(SP),SP
        MOVEM.L   (SP)+,D2-D3/A0
        RTS
ResetData:
        ; The shutdown of a channel, in the same form as initData.
        DC.B      $02,9                         ; no interrupts from the chip
        DC.B      4,$FF                         ; svStopBits
        DC.B      1,$FF                         ; svWR1AVal: no interrupts from this channel
        DC.B      3,$FF                         ; receiver off
        DC.B      5,$FF                         ; svWR5AVal: transmitter off
        DC.B      $08,15                        ; only a change of DCD causes an interrupt
        DC.B      $01,1                         ; external/status interrupts on
        DC.B      $0A,9                         ; interrupts from the chip on

;---------------------------------------------------------------------------------------------------
; AOutClose                                                                                 $03100A
;
; The close routine of .AOut. It gives the addresses for port A to ABClose, which has the remaining
; part of the routine.
;
; Name:  Apple, PatchPlusROM.a:5644
; In:    A1.L  DCE of .AOut
; Out:   D0.L  0
; Uses:  D0-D4, A0, A2-A6
; Apple: Patches/PatchPlusROM.a:5644-5649
;---------------------------------------------------------------------------------------------------
AOutClose:
        CLR.L     PollProc                      ; from here, the disk driver and .MPP discard the bytes that they read from the port
        LEA       Lvl2DT+16,A4
        LEA       ExtStsDT+8,A5
        LEA       SerialVars,A6
        MOVEQ     #4,D3                         ; port A, for _SerialPower
        BRA.S     ABClose

;---------------------------------------------------------------------------------------------------
; BOutClose                                                                                 $03101E
;
; The close routine of .BOut, and the remaining part of AOutClose. It waits for the end of the last
; byte, and turns off the channel. It continues into SerShutDown, which also switches the power of
; the port off.
;
; Name:  Apple, PatchPlusROM.a:5651
; In:    A1.L  DCE of the output driver
; Out:   D0.L  0
; Uses:  D0-D4, A0, A2-A6
; Apple: Patches/PatchPlusROM.a:5651-5692
;---------------------------------------------------------------------------------------------------
BOutClose:
        LEA       Lvl2DT,A4
        LEA       ExtStsDT,A5
        LEA       ABusVars,A6
        MOVEQ     #0,D3                         ; port B, for _SerialPower
ABClose:
        PEA       BOutClose.fromClose(PC)
        MOVE.L    vAsyncPatch,-(SP)
        RTS
BOutClose.fromClose:
        MOVEA.L   (A6),A2                       ; A2 = the variables
        TST.B     svCtlOptions(A2)              ; must DTR stay as it is?
        BMI.S     BOutClose.keepDTR             ; yes, but ResetData writes svWR5AVal. Its DTR bit is that of the last set-up, because calls 17 and 18 change only svLastWR5
        BCLR      #7,svXmitBits(A2)
        BCLR      #7,svWR5AVal(A2)              ; clear DTR: a modem disconnects
        ; ResetData uses svWR5AVal and not svXmitBits. Thus the 2 changes of svXmitBits here have
        ; no effect.
BOutClose.keepDTR:
        BCLR      #3,svXmitBits(A2)             ; transmitter off
        BSR.S     SyncOutput                    ; wait for the last byte
        LEA       ResetData(PC),A3
SerShutDown:
        MOVEQ     #$10,D1                       ; the length of the table
        BSR.W     InitSCC1
        LEA       svSaveExInt(A2),A3
        MOVE.L    (A3)+,(A5)
        MOVE.L    (A3)+,(A4)+                   ; transmit
        ADDQ.L    #4,A4                         ; the external/status entry did not change
        MOVE.L    (A3)+,(A4)+                   ; receive
        MOVE.L    (A3),(A4)                     ; special condition
        LEA       svSleepQ(A2),A0
        _SleepQRemove
        MOVEA.L   dCtlStorage(A1),A0
        _DisposHandle
        CLR.L     dCtlStorage(A1)
        CLR.L     (A6)                          ; no variables: the port is closed
        MOVEQ     #-1,D0                        ; $FF: the port is free
        LEA       PortAUse,A0
        TST.B     D3
        BNE.S     BOutClose.free                ; port A
        TST.B     (A0)+                         ; the next byte is PortBUse
BOutClose.free:
        MOVE.B    D0,(A0)
        MOVE.W    D3,D0
        ORI.B     #$80,D0                       ; bit 7 = 1: power off
        _SerialPower
        ; The close routine of .AIn and .BIn starts here. It has no work, because the close routine
        ; of the output driver does all of it. But if a program opened only the input driver, no
        ; routine makes the port free again, and its power stays on.
AInClose:
        MOVEQ     #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; SyncOutput                                                                                $031096
;
; Waits until the SCC sent the last bit of the last byte. A channel that cannot send does not stop
; the computer, because the routine ends after 65536 tests.
;
; Name:  Apple, PatchSEROM.a:3190
; In:    A2.L  the variables of the port
; Out:   none
; Uses:  none
;---------------------------------------------------------------------------------------------------
SyncOutput:
        MOVEM.L   D0-D1/A0-A1,-(SP)
        BSR.W     SerSCCAddrs
        MOVEQ     #-1,D1                        ; 65536 tests
SyncOutput.again:
        MOVE.W    SR,-(SP)                      ; interrupts off only for each test
        ORI.W     #hiIntMask,SR
        MOVE.B    (A0),D0                       ; a read: the next write selects a register
        MOVE.B    #1,(A1)                       ; register 1
        MOVE.B    (A0),D0
        MOVE.W    (SP)+,SR
        LSR.B     #1,D0                         ; bit 0 = all sent
        DBCS      D1,SyncOutput.again           ; not yet
        MOVEM.L   (SP)+,D0-D1/A0-A1
        RTS

;---------------------------------------------------------------------------------------------------
; AStatus                                                                                   $0310BC
;
; The status routine of .AIn and .AOut. It gets the variables of port A and goes to ABStatus.
;
; Name:  Apple, PatchPlusROM.a:5725
; In:    A0.L  parameter block
;        A1.L  DCE
; Out:   as ABStatus
; Uses:  D0-D3, A0, A2, A3, and what the driver and the completion routine change, but not A1
;---------------------------------------------------------------------------------------------------
AStatus:
        MOVEA.L   SerialVars,A2
        BRA.S     ABStatus

;---------------------------------------------------------------------------------------------------
; BStatus                                                                                   $0310C2
;
; The status routine of .BIn and .BOut, and the code that port A and port B share. It knows 2 calls.
;
; Call 2 (SerGetBuf): the number of bytes in the input buffer, a long. Call 8 (SerStatus): the
; record SerStaRec of 6 bytes. The errors go back to 0 after each call 8.
;
; Name:  Apple, PatchPlusROM.a:5728
; In:    A0.L  parameter block
;        A1.L  DCE
; Out:   D0.W  0 or statusErr. If the call is in the queue, also in the parameter block
; Uses:  D0-D3, A0, A2, A3, and what the driver and the completion routine change, but not A1
; Apple: Patches/PatchPlusROM.a:5732-5755. The patch uses the code in the ROM for calls 2 and 8.
; Doc:   Inside Macintosh, The Serial Drivers: SerGetBuf, SerStatus
;---------------------------------------------------------------------------------------------------
BStatus:
        MOVEA.L   ABusVars,A2
ABStatus:
        PEA       BStatus.fromStatus(PC)
        MOVE.L    vAsyncPatch,-(SP)
        RTS
BStatus.fromStatus:
        MOVE.W    ioTrap(A0),-(SP)              ; CtlExit examines the trap word
        MOVE.L    A1,-(SP)                      ; IODone gets the DCE from here
        MOVE.W    SR,-(SP)
        ORI.W     #hiIntMask,SR                 ; an interrupt must not change the variables between 2 steps
        LEA       csCode(A0),A0
        MOVEQ     #statusErr,D0
        MOVE.L    A2,D1
        BLE.W     CtlExit                       ; 0 or negative: the output driver is not open
        MOVE.W    (A0)+,D1
BStatus.backToStatus:
        SUBQ.W    #2,D1                         ; call 2?
        BNE.S     BStatus.notGetBuf
        BSR.W     GetBufRegs                    ; D1 = the insert index, D2 = the remove index, D3 = the size
        BSR.W     GetBufCnt                     ; D0 = the number of bytes
        CLR.W     (A0)+                         ; the high word of the long
        MOVE.W    D0,(A0)
        BRA.S     CtlGood
BStatus.notGetBuf:
        SUBQ.W    #6,D1                         ; call 8?
        BNE.S     CtlExit
        MOVE.W    svAsyncErr(A2),(A0)+          ; cumErrs and xOffSent
        CLR.B     svAsyncErr(A2)                ; start again with no errors
        MOVE.L    svReadCmd(A2),(A0)+           ; rdPend, wrPend, ctsHold and xOffHold
        BRA.S     CtlGood

;---------------------------------------------------------------------------------------------------
; AControl                                                                                  $03110E
;
; The control routine of .AIn and .AOut. It gets the variables of port A and goes to Control_SERD.
;
; Name:  Apple, PatchPlusROM.a:5766
; In:    A0.L  parameter block
;        A1.L  DCE
; Out:   as Control_SERD
; Uses:  D0-D4, A0, A2-A4, and what the driver and the completion routine change, but not A1
;---------------------------------------------------------------------------------------------------
AControl:
        MOVEA.L   SerialVars,A2
        BRA.S     Control_SERD

;---------------------------------------------------------------------------------------------------
; BControl                                                                                  $031114
;
; The control routine of .BIn and .BOut, and the code that port A and port B share. It calls the
; routine for the control code from SerCtlTable. Call 1 (KillIO) is here.
;
; Name:  Apple, PatchPlusROM.a:5769
; In:    A0.L  parameter block
;        A1.L  DCE
; Out:   D0.W  0 or controlErr. If the call is in the queue, also in the parameter block. KillIO
;              does not set D0: it stays 0, as GoDriver gave it
; Uses:  D0-D4, A0, A2-A4, and what the driver and the completion routine change, but not A1
; Apple: Patches/PatchPlusROM.a:5773-5787. It has only calls 8, 13 and 16, the ROM has the others.
;---------------------------------------------------------------------------------------------------
BControl:
        MOVEA.L   ABusVars,A2
Control_SERD:
        PEA       BControl.fromControl(PC)
        MOVE.L    vAsyncPatch,-(SP)
        RTS
BControl.fromControl:
        MOVE.W    ioTrap(A0),-(SP)
        MOVE.L    A1,-(SP)
        MOVE.W    SR,-(SP)
        ORI.W     #hiIntMask,SR                 ; an interrupt must not change the variables between 2 steps
        LEA       csCode(A0),A0
        MOVE.W    (A0)+,D1
BControl.backToControl:
        SUBQ.W    #1,D1                         ; call 1, KillIO?
        BNE.S     BControl.notKill
        ; D0 is not set here, but the result is 0: GoDriver puts 0 into D0 before each call of a
        ; driver ($006692). The patch of Apple also clears D0 (PatchPortableROM.a:2482). For this
        ; ROM that is not necessary.
        MOVE.L    A2,D2
        BLE.S     BControl.killed               ; the output driver is not open
        CLR.W     svReadCmd(A2)                 ; also svWriteCmd. This also stops a request of the other driver of the port, and that request does not end
        CLR.L     svBufIndex(A2)                ; also svBufOutdex: the buffer is empty
BControl.killed:
        MOVE.W    (SP)+,SR
        ADDQ.W    #6,SP                         ; remove the DCE and the trap word
        RTS                                     ; back to the Device Manager, which ends the requests
BControl.notKill:
        MOVE.L    A2,D2
        BLE.S     CtrlErr                       ; not open: error
        LEA       SerCtlTable(PC),A1
        SUBQ.W    #7,D1
        BMI.S     CtrlErr                       ; calls 0 and 2 to 7 are not correct
        CMPI.W    #$13,D1                       ; the last call is 27
        BHI.S     CtrlErr
        ADD.W     D1,D1
        MOVE.W    0(A1,D1.W),D1                 ; the offset of the routine
        MOVE.B    svLastWR5(A2),D0              ; no routine of the table reads this value
        JSR       0(A1,D1.W)                    ; A0 = csParam
CtlGood:
        MOVEQ     #0,D0
CtlExit:
        MOVE.W    (SP)+,SR
        MOVEA.L   (SP)+,A1                      ; A1 = the DCE, for IODone
        BTST      #noQueueBit,(SP)+             ; an immediate call?
        BEQ.S     SerIODone
        RTS                                     ; yes: it is not in the queue, only return
SerIODone:
        MOVE.L    JIODone,-(SP)                 ; a jump that does not change A0
        RTS

;---------------------------------------------------------------------------------------------------
; SerCtlReject                                                                              $03117E
;
; The routine for control call 15, which does not exist. It removes its return address and goes to
; the error exit.
;
; Name:  ours
; In:    none
; Out:   D0.W  controlErr
; Uses:  D0, D1, A0, A1, and what the driver and the completion routine change
;---------------------------------------------------------------------------------------------------
SerCtlReject:
        ADDQ.W    #4,SP
CtrlErr:
        MOVEQ     #controlErr,D0
        BRA.S     CtlExit
SerCtlTable:
        DC.W      CtlConfig-SerCtlTable         ; 8: SerReset, new configuration
        DC.W      CtlBuffer-SerCtlTable         ; 9: SerSetBuf, a different input buffer
        DC.W      CtlHShake-SerCtlTable         ; 10: SerHShake, flow control
        DC.W      CtlClrBrk-SerCtlTable         ; 11: SerClrBrk, end a break
        DC.W      CtlSetBrk-SerCtlTable         ; 12: SerSetBrk, start a break
        DC.W      CtlSetSpd-SerCtlTable         ; 13: set the speed in baud
        DC.W      CtlHShakeDTR-SerCtlTable      ; 14: as 10, and the DTR option
        DC.W      SerCtlReject-SerCtlTable      ; 15: does not exist
        DC.W      SetCtlOptions-SerCtlTable     ; 16: options
        DC.W      CtlSetDTR-SerCtlTable         ; 17: set DTR
        DC.W      CtlClrDTR-SerCtlTable         ; 18: clear DTR
        DC.W      CtlPEChar-SerCtlTable         ; 19: the character that replaces parity errors
        DC.W      CtlPEAltChar-SerCtlTable      ; 20: as 19, with a second character
        DC.W      CtlHoldOut-SerCtlTable        ; 21: stop the output, as after an XOff
        DC.W      ContOut-SerCtlTable           ; 22: continue the output, as after an XOn
        DC.W      SerXOnIfOff-SerCtlTable       ; 23: send XOn if the driver sent XOff
        DC.W      CtlForceXOn-SerCtlTable       ; 24: always send XOn
        DC.W      CtlXOff-SerCtlTable           ; 25: send XOff if the driver did not send it
        DC.W      CtlForceXOff-SerCtlTable      ; 26: always send XOff
        DC.W      CtlResetChan-SerCtlTable      ; 27: reset the channel

;---------------------------------------------------------------------------------------------------
; CtlConfig                                                                                 $0311AC
;
; Control call 8, SerReset: gives the port a new speed, data bits, stop bits and parity. If the
; configuration does not change, the routine does not touch the SCC.
;
; Name:  Apple, PatchPlusROM.a:5804
; In:    A0.L  csParam: the configuration word
;        A2.L  the variables of the port
; Out:   none
; Uses:  D0-D4, A0, A3, A4
; Doc:   Inside Macintosh, The Serial Drivers: SerReset
;---------------------------------------------------------------------------------------------------
CtlConfig:
        MOVE.W    (A0)+,D4
        CMP.W     svLastSetup(A2),D4
        BEQ.S     SerBufRTS                     ; the same: no work
        BRA.W     ToInitSCC

;---------------------------------------------------------------------------------------------------
; CtlBuffer                                                                                 $0311B8
;
; Control call 9, SerSetBuf: uses a buffer of the program for the input. If the length is 0, the
; driver uses its own buffer again. Bytes that are in the old buffer are lost.
;
; Name:  Apple, PatchIIROM.a:4145
; In:    A0.L  csParam: address of the buffer (long), length (word)
;        A2.L  the variables of the port
; Out:   none
; Uses:  D1, A0, A3, A4
; Doc:   Inside Macintosh, The Serial Drivers: SerSetBuf
;---------------------------------------------------------------------------------------------------
CtlBuffer:
        CLR.L     svBufIndex(A2)                ; also svBufOutdex: empty
        MOVEA.L   (A0)+,A4
        MOVE.W    (A0),D1                       ; the length
        BNE.S     FinishCall9                   ; 0: continue into the next routine

;---------------------------------------------------------------------------------------------------
; InstllLBuf                                                                                $0311C2
;
; Uses the input buffer of 64 bytes that is in the variables of the port. The code from FinishCall9
; sets the 2 limits for the flow control: each is a quarter of the size.
;
; Name:  Apple, ROM_InstllLBuf in PatchPlusROM.a:5055
; In:    A2.L  the variables of the port
; Out:   none
; Uses:  D1, A3, A4
;---------------------------------------------------------------------------------------------------
InstllLBuf:
        LEA       svLocalBuf(A2),A4
        MOVEQ     #svLclBufSize,D1
FinishCall9:
        LEA       svInBufPtr(A2),A3
        MOVE.L    A4,(A3)+
        MOVE.W    D1,(A3)+                      ; svBufSize
        LSR.W     #2,D1                         ; a quarter of the size
        MOVE.W    D1,(A3)+                      ; svBufLow: the input starts again when only this number of bytes is left
        MOVE.W    D1,(A3)+                      ; svBufHigh: the input stops when less than this number is free
SerBufRTS:
        RTS

;---------------------------------------------------------------------------------------------------
; CtlHShakeDTR                                                                              $0311D8
;
; Control call 14: the same as call 10, but the last byte of the record also has a function. It
; turns the flow control with the DTR line on or off.
;
; Name:  ours
; In:    A0.L  csParam: the record SerShk, 8 bytes
;        A2.L  the variables of the port
; Out:   none
; Uses:  D0, D1, A0, A1, A3, and what the driver and the completion routine change
; Doc:   Inside Macintosh, The Serial Drivers: call 14
;---------------------------------------------------------------------------------------------------
CtlHShakeDTR:
        MOVE.B    shNull(A0),-(SP)              ; fDTR, the new option. A byte on the stack uses a word
        BRA.S     SerSetHShake

;---------------------------------------------------------------------------------------------------
; CtlHShake                                                                                 $0311DE
;
; Control call 10, SerHShake: sets the flow control, the errors that stop a read, and the line
; changes that cause an event.
;
; Name:  ours
; In:    A0.L  csParam: the record SerShk, 8 bytes. The driver does not read the last byte
;        A2.L  the variables of the port
; Out:   none
; Uses:  D0, D1, A0, A1, A3, and what the driver and the completion routine change
; Doc:   Inside Macintosh, The Serial Drivers: SerHShake
;---------------------------------------------------------------------------------------------------
CtlHShake:
        MOVE.B    svInHWHS(A2),-(SP)            ; the DTR option does not change
SerSetHShake:
        TST.B     svSWHS(A2)                    ; did XOff control the output until now?
        BNE.S     CtlHShake.wasOn
        CLR.B     svXOFFlag(A2)                 ; no: forget an XOff that came before
CtlHShake.wasOn:
        MOVE.L    (A0)+,svSWHS(A2)              ; fXOn, fCTS, xOn and xOff
        MOVE.W    (A0)+,svOptions(A2)           ; errs and evts
        MOVE.B    (A0)+,D0                      ; fInX
        MOVE.B    D0,svInSWHS(A2)
        MOVE.B    D0,svInSWHS1(A2)
        BNE.S     CtlHShake.inputSet            ; the driver uses XOff for the input
        BSR.W     SerXOnIfOff                   ; it does not: send XOn if the other side waits for it
CtlHShake.inputSet:
        BSR.W     ContOut1                      ; the new values can let the output continue
        MOVE.B    (SP)+,D0                      ; the DTR option
        CMP.B     svInHWHS(A2),D0
        BEQ.S     CtlHShake.exit                ; no change
        MOVE.B    D0,svInHWHS(A2)
        BEQ.S     CtlSetDTR                     ; now off: set the DTR line
CtlHShake.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; SetCtlOptions                                                                             $031218
;
; Control call 16: keeps the option byte. The driver uses only bit 7: 1 = do not change DTR when the
; driver closes. The driver of System 7 also uses bit 6: 1 = the clock comes from the CTS line
; (Technical Note DV 555, PatchPortableROM.a:2491-2511).
;
; Name:  Apple, PatchPlusROM.a:5889
; In:    A0.L  csParam: the option byte
;        A2.L  the variables of the port
; Out:   none
; Uses:  none
; Doc:   Inside Macintosh, The Serial Drivers: call 16
;---------------------------------------------------------------------------------------------------
SetCtlOptions:
        MOVE.B    (A0),svCtlOptions(A2)
        RTS

;---------------------------------------------------------------------------------------------------
; CtlClrDTR                                                                                 $03121E
;
; Control call 18: clears the DTR line. The input flow control also uses this routine to stop the
; other side.
;
; Name:  Apple, PatchPlusROM.a:5858
; In:    A2.L  the variables of the port
; Out:   none
; Uses:  D0, D1, A3
;---------------------------------------------------------------------------------------------------
CtlClrDTR:
        BCLR      #7,svLastWR5(A2)              ; the DTR bit of SCC register 5
        BSET      #svFlowDTR,svFlowOff(A2)      ; the driver cleared DTR
        BRA.S     CtlClrBrk

;---------------------------------------------------------------------------------------------------
; CtlSetDTR                                                                                 $03122C
;
; Control call 17: sets the DTR line. The input flow control also uses this routine to start the
; other side again. It continues into CtlClrBrk, which writes the register.
;
; Name:  Apple, PatchPlusROM.a:5858
; In:    A2.L  the variables of the port
; Out:   none
; Uses:  D0, D1, A3
;---------------------------------------------------------------------------------------------------
CtlSetDTR:
        BSET      #7,svLastWR5(A2)
        BCLR      #svFlowDTR,svFlowOff(A2)
CtlClrBrk:
        MOVE.B    svLastWR5(A2),D0              ; the break bit is always 0 in it
        BRA.S     SerWriteWR5

;---------------------------------------------------------------------------------------------------
; CtlSetBrk                                                                                 $03123E
;
; Control call 12, SerSetBrk: starts a break. Before that, it waits until the SCC sent its last
; byte, but only for 65536 tests. The break continues until the next write to SCC register 5.
; Calls 11, 17 and 18, a new set-up, a close, and the flow control with DTR write this register.
;
; Name:  ours
; In:    A2.L  the variables of the port
;        4(SP).W  the status register of the caller of the driver
; Out:   none
; Uses:  D0, D1, A3
;---------------------------------------------------------------------------------------------------
CtlSetBrk:
        MOVE.W    4(SP),SR                      ; interrupts as before the call: the wait can be long
        BSR.W     SyncOutput
        ORI.W     #hiIntMask,SR
        MOVE.B    svLastWR5(A2),D0
        BSET      #4,D0                         ; the break bit
SerWriteWR5:
        MOVEQ     #5,D1                         ; SCC register 5

;---------------------------------------------------------------------------------------------------
; CtlSet                                                                                    $031254
;
; Writes a value to a register of the SCC channel.
;
; Name:  Apple, ToCtlSet in PatchSEROM.a:3171
; In:    A2.L  the variables of the port
;        D1.B  the register
;        D0.B  the value
; Out:   none
; Uses:  A3
;---------------------------------------------------------------------------------------------------
CtlSet:
        BSR.W     SerTxStatus                   ; A3 = the address to write the control register
        MOVE.B    D1,(A3)
        MOVE.B    D0,(A3)
        RTS

;---------------------------------------------------------------------------------------------------
; CtlSetSpd                                                                                 $03125E
;
; Control call 13: sets the speed from a number in baud. It gives back the speed that the chip can
; make. If svLastSetup has this speed constant, the routine does not touch the SCC.
;
; In:    A0.L  csParam: the speed in baud, a word
;        A2.L  the variables of the port
; Out:   csParam  the real speed
; Uses:  D0-D3, A3
; Name:  Apple, PatchPlusROM.a:5826
; Apple: Patches/PatchPlusROM.a:5827-5855. That version has a mask of 9 bits and the constant of the
;        older machines
; Doc:   Inside Macintosh, The Serial Drivers: call 13
;---------------------------------------------------------------------------------------------------
CtlSetSpd:
        MOVE.L    #hcClockConst,D2              ; 3.672 MHz divided by 32 (16 clocks a bit, and 2 in the rate generator)
        MOVE.L    D2,D3
        MOVEQ     #0,D0
        MOVE.W    (A0),D0
        MOVE.L    D0,D1
        LSR.W     #1,D1                         ; half of the divisor, to round
        ADD.L     D1,D2
        DIVU.W    D0,D2                         ; a speed of 0 causes a divide error here
        MOVE.W    D2,D1
        SUBQ.W    #2,D2                         ; D2 = the speed constant: the quotient - 2
        DIVU.W    D1,D3                         ; the real speed
        MOVE.W    D3,(A0)
        MOVE.W    #$3FF,D0                      ; the configuration word has 10 bits for the constant
        CMP.W     D0,D2
        BLS.S     CtlSetSpd.fits
        CLR.W     svLastSetup(A2)               ; it does not fit: 0 is not a correct configuration word. The next call 13 with the constant 0 (57600 baud) then does no work
        BRA.S     CtlSetSpd.newSpeed
CtlSetSpd.fits:
        AND.W     svLastSetup(A2),D0
        CMP.W     D0,D2
        BEQ.S     CtlSetSpd.exit                ; the same constant: no work
        ANDI.W    #$FC00,svLastSetup(A2)        ; keep the other bits
        OR.W      D2,svLastSetup(A2)
CtlSetSpd.newSpeed:
        MOVE.B    D2,svBaudLo(A2)
        LSR.W     #8,D2
        MOVE.B    D2,svBaudHi(A2)
        ; This set-up takes the DTR bit from svXmitBits. Control calls 17 and 18 change only
        ; svLastWR5. Thus a new speed can undo call 18: DTR comes on again, but svLastWR5 says that
        ; it is off. The patch of Apple for the Plus puts the DTR bit of svLastWR5 into the 2 values
        ; first (PatchPlusROM.a:5862-5879).
        BSR.W     InitSCC_SERD                  ; set up the channel
CtlSetSpd.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; CtlHoldOut                                                                                $0312AA
;
; Control call 21: stops the output, but only if fXOn is on. An XOn, call 22, or a call 10 or 14
; that turns fXOn off, starts it again. Apple's book says that call 24 does this also, but
; CtlForceXOn does not change svXOFFlag.
;
; Name:  ours
; In:    A2.L  the variables of the port
; Out:   none
; Uses:  none
; Doc:   Inside Macintosh, The Serial Drivers: call 21
;---------------------------------------------------------------------------------------------------
CtlHoldOut:
        ST        svXOFFlag(A2)
        RTS

;---------------------------------------------------------------------------------------------------
; CtlForceXOn                                                                               $0312B0
;
; Control call 24: sends an XOn in all conditions. It also starts the automatic flow control with
; XOff again, if the program asked for it.
;
; Name:  ours
; In:    A2.L  the variables of the port
; Out:   none
; Uses:  D0, A3
; Doc:   Inside Macintosh, The Serial Drivers: call 24
;---------------------------------------------------------------------------------------------------
CtlForceXOn:
        BCLR      #svFlowXOff,svFlowOff(A2)     ; the last character is not XOff
        MOVE.B    svInSWHS1(A2),svInSWHS(A2)
        MOVE.B    svXONChar(A2),D0
SerSendFlow:
        BRA.W     SerPutNow

;---------------------------------------------------------------------------------------------------
; CtlForceXOff                                                                              $0312C4
;
; Control call 26: sends an XOff in all conditions. The automatic flow control with XOff stops. Thus
; the driver does not send an XOn until call 23 or 24, or a new call 10 or 14.
;
; Name:  ours
; In:    A2.L  the variables of the port
; Out:   none
; Uses:  D0, A3
; Doc:   Inside Macintosh, The Serial Drivers: call 26
;---------------------------------------------------------------------------------------------------
CtlForceXOff:
        BSET      #svFlowXOff,svFlowOff(A2)
        CLR.B     svInSWHS(A2)
        MOVE.B    svXOFFChar(A2),D0
        BRA.S     SerSendFlow

;---------------------------------------------------------------------------------------------------
; CtlResetChan                                                                              $0312D4
;
; Control call 27: resets the channel in the SCC. The variables do not change. The channel does not
; operate until a new set-up, and CtlConfig makes one only if the configuration word changes.
;
; The value also has bit 3 = 0. This is the master interrupt enable of the SCC, for the 2 channels.
; The chip takes this bit together with the reset (SCC manual UM010901, 2.3.7). Thus the other port
; also gets no interrupts until the next set-up or close of a channel.
;
; Name:  ours
; In:    A2.L  the variables of the port
; Out:   none
; Uses:  D0, D1, A3
; Doc:   Inside Macintosh, The Serial Drivers: call 27
;---------------------------------------------------------------------------------------------------
CtlResetChan:
        MOVE.B    svSCCReset(A2),D0
        MOVEQ     #9,D1                         ; SCC register 9
        BRA.W     CtlSet

;---------------------------------------------------------------------------------------------------
; CtlPEAltChar                                                                              $0312DE
;
; Control call 20: sets the character that replaces an input byte with a parity error, and the
; character that replaces a correct byte with the same code.
;
; Name:  ours
; In:    A0.L  csParam: the 2 characters
;        A2.L  the variables of the port
; Out:   none
; Uses:  none
; Doc:   Inside Macintosh, The Serial Drivers: call 20
;---------------------------------------------------------------------------------------------------
CtlPEAltChar:
        MOVE.W    (A0),svPEChar(A2)             ; and svAltChar
        RTS

;---------------------------------------------------------------------------------------------------
; CtlPEChar                                                                                 $0312E4
;
; Control call 19: sets the character that replaces an input byte with a parity error. A correct
; byte with the same code loses its bit 7.
;
; Name:  ours
; In:    A0.L  csParam: the character
;        A2.L  the variables of the port
; Out:   none
; Uses:  none
; Doc:   Inside Macintosh, The Serial Drivers: call 19
;---------------------------------------------------------------------------------------------------
CtlPEChar:
        MOVE.B    (A0),svPEChar(A2)
        MOVE.B    (A0),svAltChar(A2)
        BCLR      #7,svAltChar(A2)
        RTS

;---------------------------------------------------------------------------------------------------
; AOutPrime                                                                                 $0312F4
;
; The prime routine of .AOut: a write request. It gets the variables of port A and goes to
; ABOutPrime.
;
; Name:  Apple, ROM_AOutEntryPrime in PatchSEROM.a:3204
; In:    A1.L  DCE of .AOut
; Out:   as BOutPrime
; Uses:  D0, D1, A0, A2, A3, and what the driver and the completion routine change, but not A1
;---------------------------------------------------------------------------------------------------
AOutPrime:
        MOVEA.L   SerialVars,A2
        BRA.S     ABOutPrime

;---------------------------------------------------------------------------------------------------
; BOutPrime                                                                                 $0312FA
;
; The prime routine of .BOut, and the code for port A and port B. It sends the first byte of a write
; request. The transmit interrupt sends the other bytes: it comes back to SerSendNext for each one.
;
; Name:  Apple, PatchPlusROM.a:5244. ABOutPrime is backToBOutPrime in PatchSEROM.a:3214
; In:    A1.L  DCE of the output driver
; Out:   D0.W  0. The request is complete only when SerIODone is called
; Uses:  D0, D1, A0, A2, A3, and what the driver and the completion routine change, but not A1
;---------------------------------------------------------------------------------------------------
BOutPrime:
        MOVEA.L   ABusVars,A2
ABOutPrime:
        MOVE.W    SR,-(SP)
        ORI.W     #hiIntMask,SR
        ST        svWriteCmd(A2)                ; a write request waits
        BSR.S     SerOutHeld                    ; must the output wait?
        BNE.S     BOutPrime.wait                ; yes: ContOut1 starts it later
SerSendNext:
        BSR.S     SerTxStatus                   ; A3 = the address to write the control register
        BEQ.S     BOutPrime.wait                ; the transmitter has a byte: its interrupt comes later
        MOVE.B    svSendXOnff(A2),D0            ; an XOn or XOff goes first
        CLR.B     svSendXOnff(A2)
        ANDI.W    #$FF,D0
        BNE.S     BOutPrime.send
        MOVEA.L   JFetch,A0                     ; get the next byte of the request. Bit 15 of D0 = it is the last one
        JSR       (A0)
BOutPrime.send:
        MOVE.B    D0,sccData(A3)                ; the data register is 4 bytes after the control register
        TST.W     D0                            ; the last byte?
        BMI.S     BOutPrime.last
BOutPrime.wait:
        MOVEQ     #0,D0
        MOVE.W    (SP)+,SR
        RTS
        ; The request is complete when the last byte goes into the chip. At that time the chip did
        ; not send it.
BOutPrime.last:
        CLR.B     svWriteCmd(A2)
        MOVE.W    (SP)+,SR
GoodFinish:
        MOVEQ     #0,D0
        BRA.W     SerIODone

;---------------------------------------------------------------------------------------------------
; SerTxStatus                                                                               $03133E
;
; Finds out if the transmitter can accept a byte, and gives the address to write to the channel.
;
; Name:  ours
; In:    A2.L  the variables of the port
; Out:   A3.L  the address to write the control register
;        Z     1 = the transmitter is full, 0 = it can accept a byte
; Uses:  A3
;---------------------------------------------------------------------------------------------------
SerTxStatus:
        MOVEA.L   SCCRd,A3
        ADDA.W    svSCCOffset(A2),A3
        TST.B     (A3)                          ; a read: the next write selects a register
        MOVE.W    (SP),(SP)                     ; no change on the stack: only time for the chip
        BTST      #2,(A3)                       ; register 0, bit 2: the transmit buffer is empty
        ADDA.L    #$8000,A3                     ; from the read address to the write address. ADDA does not change Z
        RTS

;---------------------------------------------------------------------------------------------------
; SerOutHeld                                                                                $031356
;
; Finds out if the other side told the driver to stop the output. It can do this with an XOff
; character or with the CTS line.
;
; Name:  ours
; In:    A2.L  the variables of the port
; Out:   D0.L  1 = the output must wait, 0 = it can continue. Z has the same result
; Uses:  D0
;---------------------------------------------------------------------------------------------------
SerOutHeld:
        TST.B     svSWHS(A2)
        BEQ.S     SerOutHeld.noXOff
        TST.B     svXOFFlag(A2)                 ; an XOff came, and no XOn after it
        BNE.S     SerOutHeld.hold
SerOutHeld.noXOff:
        TST.B     svHWHS(A2)
        BEQ.S     SerOutHeld.free
        TST.B     svCTSFlag(A2)
        BEQ.S     SerOutHeld.free
SerOutHeld.hold:
        MOVEQ     #1,D0
        RTS
SerOutHeld.free:
        MOVEQ     #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; TBIntHnd                                                                                  $031376
;
; The interrupt handler for the transmitter of port B. It gets the variables of port B and goes to
; TXIntHnd.
;
; Name:  Apple, PatchPlusROM.a:6139
; In:    A0, A1  the read and write addresses of the SCC channel
; Out:   none
; Uses:  D0, D1, A0-A3, and what the driver and the completion routine change
;---------------------------------------------------------------------------------------------------
TBIntHnd:
        MOVEA.L   ABusVars,A2
        BRA.S     TXIntHnd

;---------------------------------------------------------------------------------------------------
; TAIntHnd                                                                                  $03137C
;
; The interrupt handler for the transmitter of port A, and the code that port A and port B share.
; The transmitter is empty, thus the handler sends the next byte if there is one and it can go out.
;
; Name:  Apple, ROM_TAIntHnd in PatchSEROM.a:3160
; In:    A0, A1  the read and write addresses of the SCC channel
; Out:   none
; Uses:  D0, D1, A0-A3, and what the driver and the completion routine change
;---------------------------------------------------------------------------------------------------
TAIntHnd:
        MOVEA.L   SerialVars,A2
TXIntHnd:
        TST.B     svSendXOnff(A2)               ; an XOn or XOff goes out also when the output must wait
        BNE.S     SerSendMore
        TST.B     svWriteCmd(A2)
        BEQ.S     TAIntHnd.nothing
        BSR.S     SerOutHeld                    ; must the output wait?
        BNE.S     TAIntHnd.nothing
SerSendMore:
        MOVEA.L   (A2),A1                       ; A1 = svOutDCE, for the fetch routine
        MOVE.W    SR,-(SP)                      ; SerSendNext takes SR from the stack at its end
        BRA.W     SerSendNext
TAIntHnd.nothing:
        MOVE.B    #$28,(A1)                     ; no byte: command 5 of register 0, reset the transmit interrupt
        RTS

;---------------------------------------------------------------------------------------------------
; ContOut                                                                                   $03139E
;
; Lets the output continue after an XOn. It is also control call 22.
;
; Name:  Apple, ToContOut in PatchSEROM.a:3163
; In:    A2.L  the variables of the port
; Out:   none
; Uses:  D0, D1, A0, A1, A3, and what the driver and the completion routine change
;---------------------------------------------------------------------------------------------------
ContOut:
        CLR.B     svXOFFlag(A2)

;---------------------------------------------------------------------------------------------------
; ContOut1                                                                                  $0313A2
;
; Starts the output again if a write request waits and the other side can receive.
;
; Name:  Apple, toContOut1 in PatchSEROM.a:3172
; In:    A2.L  the variables of the port
; Out:   none
; Uses:  D0, D1, A0, A1, A3, and what the driver and the completion routine change
;---------------------------------------------------------------------------------------------------
ContOut1:
        BSR.S     SerOutHeld
        BNE.S     ContOut1.exit
        TST.B     svWriteCmd(A2)
        BNE.S     SerSendMore                   ; a request waits: send its next byte
ContOut1.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; AInPrime                                                                                  $0313AE
;
; The prime routine of .AIn: a read request. It gets the variables of port A and goes to ABInPrime.
;
; Name:  Apple, ROM_AInEntryPrime in PatchSEROM.a:3200
; In:    A1.L  DCE of .AIn
; Out:   as BInPrime
; Uses:  D0-D3, A0, A2, A3, and what the driver and the completion routine change, but not A1
;---------------------------------------------------------------------------------------------------
AInPrime:
        MOVEA.L   SerialVars,A2
        BRA.S     ABInPrime

;---------------------------------------------------------------------------------------------------
; BInPrime                                                                                  $0313B4
;
; The prime routine of .BIn, and the code for port A and port B. It gives the program the bytes that
; are in the input buffer. If they are not sufficient, the request waits, and the receive interrupt
; gives the other bytes directly to the program.
;
; Name:  Apple, PatchPlusROM.a:5239. ABInPrime is backToBInPrime in PatchSEROM.a:3213
; In:    A1.L  DCE of the input driver
; Out:   D0.W  0, or readErr if the output driver is not open
; Uses:  D0-D3, A0, A2, A3, and what the driver and the completion routine change, but not A1
;---------------------------------------------------------------------------------------------------
BInPrime:
        MOVEA.L   ABusVars,A2
ABInPrime:
        MOVEQ     #readErr,D0
        MOVE.L    A2,D1
        BLE.W     SerIODone                     ; 0 or negative: the output driver is not open
        BSR.S     GetBufRegs                    ; A3 = the buffer, D2 = the remove index, D3 = the size
BInPrime.nextByte:
        MOVE.W    SR,-(SP)
        ORI.W     #hiIntMask,SR
        CMP.W     svBufIndex(A2),D2
        BEQ.S     BInPrime.empty                ; the buffer is empty
        MOVE.B    0(A3,D2.W),D0
        ADDQ.W    #1,D2
        CMP.W     D3,D2                         ; not at the end of the buffer
        BNE.S     BInPrime.index
        MOVEQ     #0,D2
BInPrime.index:
        MOVE.W    D2,svBufOutdex(A2)
        BSR.S     toStash                       ; give the byte to the program
        MOVE.W    (SP)+,SR                      ; interrupts on for a moment after each byte
        TST.W     D0                            ; negative: that was the last byte
        BPL.S     BInPrime.nextByte
        BSR.S     SerInRoom                     ; let the other side send again, if there is space
        BRA.W     GoodFinish
BInPrime.empty:
        ST        svReadCmd(A2)                 ; the request waits for StashIt
        BRA.S     SerInRoom1

;---------------------------------------------------------------------------------------------------
; SerInRoom                                                                                 $0313F2
;
; Starts the input again if the driver stopped it and the buffer is almost empty.
;
; Name:  ours
; In:    A2.L  the variables of the port
; Out:   D0.L  0
; Uses:  D0-D3, A3
;---------------------------------------------------------------------------------------------------
SerInRoom:
        MOVE.W    SR,-(SP)
        ORI.W     #hiIntMask,SR
SerInRoom1:
        TST.W     svInSWHS(A2)                  ; and svInHWHS, in one word: is there input flow control?
        BEQ.S     SerInRoom.exit
        BSR.S     GetBufRegs
        BSR.S     GetBufCnt                     ; D0 = the number of bytes in the buffer
        CMP.W     svBufLow(A2),D0
        BHI.S     SerInRoom.exit                ; more than a quarter of the buffer is full: wait
        BSR.S     SerFlowOn
SerInRoom.exit:
        MOVEQ     #0,D0
        MOVE.W    (SP)+,SR
        RTS

;---------------------------------------------------------------------------------------------------
; toStash                                                                                   $031410
;
; Gives one input byte to the read request of the program.
;
; Name:  Apple, PatchSEROM.a:3710, in a comment. PatchIIciROM.a:4586 has ROM_toStash
; In:    A1.L  DCE of the input driver
;        D0.B  the byte
; Out:   D0.W  negative: the request is complete. The flags have the same result
; Uses:  D0
;---------------------------------------------------------------------------------------------------
toStash:
        MOVE.L    JStash,-(SP)                  ; a jump through the vector
SerStashRTS:
        RTS

;---------------------------------------------------------------------------------------------------
; GetBufRegs                                                                                $031416
;
; Gets the data about the input buffer into registers.
;
; Name:  Apple, ToGetBufRegs in PatchSEROM.a:3165
; In:    A2.L  the variables of the port
; Out:   A3.L  the buffer
;        D1.W  where the next byte goes in
;        D2.W  where the next byte comes out
;        D3.W  the size of the buffer
; Uses:  D1-D3, A3
;---------------------------------------------------------------------------------------------------
GetBufRegs:
        MOVEA.L   svInBufPtr(A2),A3
        MOVE.W    svBufSize(A2),D3
        MOVEM.W   svBufIndex(A2),D1-D2          ; and svBufOutdex
        RTS

;---------------------------------------------------------------------------------------------------
; GetBufCnt                                                                                 $031426
;
; Calculates the number of bytes in the input buffer. The buffer is a ring: if the insert index is
; the smaller one, the bytes go across the end.
;
; Name:  Apple, ToGetBufCnt in PatchSEROM.a:3166
; In:    D1-D3  from GetBufRegs
; Out:   D0.W  the number of bytes
; Uses:  D0
;---------------------------------------------------------------------------------------------------
GetBufCnt:
        MOVE.W    D1,D0
        SUB.W     D2,D0
        BCC.S     GetBufCnt.exit
        ADD.W     D3,D0                         ; across the end: add the size
GetBufCnt.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; SerFlowOn                                                                                 $031430
;
; Tells the other side that it can send again. It sets the DTR line and sends an XOn, as the options
; say, but only if the driver stopped the other side before.
;
; Name:  ours
; In:    A2.L  the variables of the port
; Out:   none
; Uses:  D0, D1, A3
;---------------------------------------------------------------------------------------------------
SerFlowOn:
        TST.B     svInHWHS(A2)
        BEQ.S     SerFlowOn.xOn
        BCLR      #svFlowDTR,svFlowOff(A2)      ; did the driver clear DTR?
        BEQ.S     SerFlowOn.xOn
        BSR.W     CtlSetDTR                     ; set DTR
SerFlowOn.xOn:
        TST.B     svInSWHS(A2)
        BEQ.S     SerStashRTS

;---------------------------------------------------------------------------------------------------
; SerXOnIfOff                                                                               $031448
;
; Sends an XOn if the driver sent an XOff before. It is also control call 23. It continues into
; SerPutFlow.
;
; Name:  ours
; In:    A2.L  the variables of the port
; Out:   none
; Uses:  D0, A3
;---------------------------------------------------------------------------------------------------
SerXOnIfOff:
        BCLR      #svFlowXOff,svFlowOff(A2)
        BEQ.S     SerStashRTS                   ; the last one was not XOff
        MOVE.B    svXONChar(A2),D0

;---------------------------------------------------------------------------------------------------
; SerPutFlow                                                                                $031454
;
; Sends an XOn or XOff for the automatic flow control. If the opposite character still waits for the
; transmitter, the 2 cancel each other, and the routine sends nothing.
;
; Name:  ours
; In:    A2.L  the variables of the port
;        D0.B  the character
; Out:   none
; Uses:  A3
;---------------------------------------------------------------------------------------------------
SerPutFlow:
        TST.B     svSendXOnff(A2)               ; does the opposite one wait?
        BEQ.S     SerPutNow                     ; no: send this one
SerNoFlow:
        CLR.B     svSendXOnff(A2)
SerFlowRTS:
        RTS
SerPutNow:
        MOVE.B    D0,svSendXOnff(A2)
        BSR.W     SerTxStatus
        BEQ.S     SerFlowRTS                    ; full: TXIntHnd sends it
        MOVE.B    D0,sccData(A3)
        BRA.S     SerNoFlow

;---------------------------------------------------------------------------------------------------
; PollDtaIn                                                                                 $031470
;
; Gets the serial input of port A that came in while a disk driver or .MPP had the interrupts off.
; That driver reads the bytes and pushes them on the stack. Then it calls this routine through
; PollProc.
; The routine gives each byte to the usual input code, and removes all of them from the stack.
;
; Name:  Apple, PatchPlusROM.a:5931
; In:    (SP)         return address. The bytes are above it, the oldest one at the highest address
;        PollStack.L  the stack pointer before the first byte
;        A5.L         register B of the VIA. Bit 7 is 0 when the SCC has an input byte
;        A6.L         the data register of SCC channel A
; Out:   SP           the value from PollStack, thus the bytes are gone
; Uses:  D0-D3, A0-A4, and what the driver and the completion routine change
; Apple: Patches/PatchPlusROM.a:5931-5953
;---------------------------------------------------------------------------------------------------
PollDtaIn:
        MOVEA.L   PollStack,A4                  ; A4 = above the oldest byte
        MOVE.L    (SP)+,PollRtnAddr             ; the return address is below the bytes: keep it
PollDtaIn.StorData:
        TST.B     (A5)
        BMI.S     PollDtaIn.takeByte            ; no new byte
        MOVE.B    (A6),-(SP)                    ; push it. A byte uses a word of the stack
        BRA.S     PollDtaIn.StorData
PollDtaIn.takeByte:
        CMPA.L    SP,A4
        BEQ.S     PollDtaIn.done
        SUBQ.W    #2,A4                         ; the next word. The byte is in its high half
        MOVE.B    (A4),D0
        LEA       SerialVars,A3
        LEA       $FD0002,A0                    ; the control register of channel A, to read
        LEA       $FD8002,A1                    ; the same, to write
        BSR.S     PollStash
        BRA.S     PollDtaIn.StorData            ; look for new bytes after each one
PollDtaIn.done:
        MOVEA.L   PollStack,SP
        MOVE.L    PollRtnAddr,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; RBIntHnd                                                                                  $0314A6
;
; The interrupt handler for the receiver of port B. It goes to RXIntHnd with the addresses for port
; B.
;
; Name:  Apple, PatchPlusROM.a:5967: NewRBIntHnd takes its place
; In:    A0, A1  the read and write addresses of the SCC channel
; Out:   none
; Uses:  D0-D3, A0-A3, and what the driver and the completion routine change
;---------------------------------------------------------------------------------------------------
RBIntHnd:
        LEA       ABusVars,A3
        BRA.S     RXIntHnd

;---------------------------------------------------------------------------------------------------
; RAIntHnd                                                                                  $0314AC
;
; The interrupt handler for the receiver of port A. From RXIntHnd the code is for port A and port B:
; it reads the byte from the chip and continues into PollStash.
;
; Name:  Apple, PatchSEROM.a:3005. PatchPortableROM.a:2168 has ROM_RAIntHnd with its address
; In:    A0, A1  the read and write addresses of the SCC channel
; Out:   none
; Uses:  D0-D3, A0-A3, and what the driver and the completion routine change
;---------------------------------------------------------------------------------------------------
RAIntHnd:
        LEA       SerialVars,A3
RXIntHnd:
        MOVE.B    sccData(A0),D0

;---------------------------------------------------------------------------------------------------
; PollStash                                                                                 $0314B4
;
; Examines one input byte. An XOn or XOff that controls the output goes no further. All other bytes
; go to StashIt.
;
; Name:  Apple, PatchPlusROM.a:5980
; In:    A3.L  SerialVars or ABusVars. The long after it is the DCE of the input driver
;        D0.B  the byte
; Out:   none
; Uses:  D0-D3, A0-A3, and what the driver and the completion routine change
; Apple: Patches/PatchPlusROM.a:5980-6065
;---------------------------------------------------------------------------------------------------
PollStash:
        MOVEA.L   (A3)+,A2
        MOVEA.L   (A3),A3
        AND.B     svCharMask(A2),D0             ; remove the bits that are not data
        MOVE.B    svPEChar(A2),D1               ; is there a character that shows parity errors?
        BEQ.S     PollStash.checkFlow
        CMP.B     D1,D0
        BNE.S     PollStash.checkFlow           ; this byte is different
        MOVE.B    svAltChar(A2),D0              ; a correct byte must not look like an error
PollStash.checkFlow:
        TST.B     svSWHS(A2)
        BEQ.S     StashIt
        CMP.B     svXONChar(A2),D0
        BEQ.W     ContOut                       ; XOn: the output continues
        CMP.B     svXOFFChar(A2),D0
        BNE.S     StashIt
        ST        svXOFFlag(A2)                 ; XOff: the output stops after the byte that is in the chip
        BRA.S     InputRTS
StashIt:
        TST.B     svReadCmd(A2)                 ; does a read request wait?
        BEQ.S     PollStash.PutInOurBuf
        MOVEA.L   A3,A1
        BSR.W     toStash
        BPL.S     InputRTS                      ; it needs more bytes
        CLR.B     svReadCmd(A2)                 ; complete
        BRA.W     GoodFinish
PollStash.PutInOurBuf:
        BSR.W     GetBufRegs
        MOVE.B    D0,0(A3,D1.W)
        ADDQ.W    #1,D1
        CMP.W     D3,D1
        BNE.S     PollStash.wrapped             ; not at the end of the buffer
        MOVEQ     #0,D1
PollStash.wrapped:
        CMP.W     D2,D1                         ; if the insert index comes to the remove index, the buffer is full
        BNE.S     PollStash.keep
        BSET      #SoftOR,svAsyncErr(A2)        ; bit 0 = the buffer had no space. The byte is lost, because the index does not change
        BRA.S     InputRTS
PollStash.keep:
        MOVE.W    D1,svBufIndex(A2)
        ; If the buffer is almost full, stop the other side with the DTR line, with an XOff, or with
        ; the 2 of them.
        TST.W     svInSWHS(A2)                  ; and svInHWHS: is there input flow control?
        BEQ.S     InputRTS
        BSR.W     GetBufCnt                     ; D0 = the number of bytes
        SUB.W     D0,D3                         ; D3 = the free space
        CMP.W     svBufHigh(A2),D3
        BCC.S     InputRTS                      ; a quarter or more is free
        TST.B     svInHWHS(A2)
        BEQ.S     CtlXOff
        BSET      #svFlowDTR,svFlowOff(A2)
        ; If DTR is off already, the routine only looks at the option for the XOff.
        BNE.S     PollStash.xOff                ; DTR is off already
        BSR.W     CtlClrDTR                     ; clear DTR
PollStash.xOff:
        TST.B     svInSWHS(A2)
        BEQ.S     InputRTS
CtlXOff:
        BSET      #svFlowXOff,svFlowOff(A2)
        BNE.S     InputRTS
        MOVE.B    svXOFFChar(A2),D0
        BSR.W     SerPutFlow
InputRTS:
        RTS

;---------------------------------------------------------------------------------------------------
; SCBIntHnd                                                                                 $031556
;
; The interrupt handler for a special condition of port B. It goes to SCIntHnd with the address for
; port B.
;
; Name:  Apple, PatchPlusROM.a:6084: NewSCBIntHnd takes its place
; In:    A0, A1  the read and write addresses of the SCC channel
; Out:   none
; Uses:  D0-D3, A0-A3, and what the driver and the completion routine change
;---------------------------------------------------------------------------------------------------
SCBIntHnd:
        LEA       ABusVars,A3
        BRA.S     SCIntHnd

;---------------------------------------------------------------------------------------------------
; SCAIntHnd                                                                                 $03155C
;
; The interrupt handler for a special condition of port A, and the code for port A and port B. An
; input byte came in with a parity, framing or overrun error. If svOptions has the bit of this error
; (after an open, it has all bits), the handler discards the byte and stops the read request. If
; not, it keeps the byte, or puts the replacement character in its place after a parity error.
;
; Name:  Apple, PatchPortableROM.a:2167 (ROM_SCAIntHnd), with its address there
; In:    A0, A1  the read and write addresses of the SCC channel
; Out:   none
; Uses:  D0-D3, A0-A3, and what the driver and the completion routine change
; Apple: Patches/PatchPlusROM.a:6092-6131
;---------------------------------------------------------------------------------------------------
SCAIntHnd:
        LEA       SerialVars,A3
SCIntHnd:
        MOVE.B    #1,(A1)                       ; select register 1, the error bits
        MOVEA.L   (A3)+,A2
        MOVEA.L   (A3),A3
        MOVE.B    (A0),D1                       ; the errors
        MOVEQ     #$70,D3                       ; bit 4 = parity, bit 5 = overrun, bit 6 = framing
        AND.B     D3,D1
        OR.B      D1,svAsyncErr(A2)             ; keep them for the status call
        MOVE.B    sccData(A0),D0
        AND.B     svCharMask(A2),D0
        MOVE.B    svOptions(A2),D2
        AND.B     D1,D2                         ; the errors that the program selected
        MOVE.B    #$30,(A1)                     ; command 6 of register 0: reset the error
        AND.B     D3,D2
        BNE.S     SCAIntHnd.abortReq            ; stop the read request
        MOVE.B    svPEChar(A2),D3
        BEQ.S     SCAIntHnd.keep                ; no replacement character
        CMP.B     D0,D3
        BNE.S     SCAIntHnd.parity              ; this byte is different
        MOVE.B    svAltChar(A2),D0              ; a correct byte must not look like an error
SCAIntHnd.parity:
        BTST      #4,D1                         ; a parity error?
        BEQ.S     SCAIntHnd.keep
        MOVE.B    D3,D0                         ; yes: the replacement character
SCAIntHnd.keep:
        BRA.W     StashIt
SCAIntHnd.abortReq:
        TST.B     svReadCmd(A2)
        BEQ.S     InputRTS                      ; no read request: only discard the byte
        MOVEQ     #rcvrErr,D0
RdReqDone:
        MOVEA.L   A3,A1
        CLR.B     svReadCmd(A2)
        BRA.W     SerIODone

;---------------------------------------------------------------------------------------------------
; ExtBIntHnd                                                                                $0315B4
;
; The handler for a change of the CTS line, or of the break status, at port B. ExtBInt calls it. It
; goes to ExtIntHnd with the address for port B.
;
; Name:  Apple, PatchIIciROM.a:4330
; In:    as ExtAIntHnd
; Out:   none
; Uses:  D0-D2, A0-A3, and what the driver and the completion routine change
;---------------------------------------------------------------------------------------------------
ExtBIntHnd:
        LEA       ABusVars,A3
        BRA.S     ExtIntHnd

;---------------------------------------------------------------------------------------------------
; ExtAIntHnd                                                                                $0315BA
;
; The handler for a change of the CTS line, or of the break status, at port A, and the code for port
; A and port B. A change of CTS can stop or start the output. A break stops the read request.
; The handler also posts an event if the program asked for it.
;
; The status call does not show a break. The driver of System 7 puts it into bit 3 of svAsyncErr
; (Technical Note DV 555, PatchPortableROM.a:2743).
;
; Name:  Apple, PatchIIciROM.a:4330
; In:    A0, A1  the read and write addresses of the SCC channel
;        D0.B  the status: bit 7 = break, bit 5 = CTS
;        D1.B  the bits that changed
; Out:   none
; Uses:  D0-D2, A0-A3, and what the driver and the completion routine change
; Apple: Patches/PatchPlusROM.a:6164-6226
;---------------------------------------------------------------------------------------------------
ExtAIntHnd:
        LEA       SerialVars,A3
ExtIntHnd:
        MOVEA.L   (A3)+,A2                      ; A2 = the variables, A3 = the DCE of the input driver
        MOVEA.L   (A3),A3
        MOVE.B    D1,D2
        AND.B     svPostOptions(A2),D2          ; does the program want an event for this change?
        BEQ.S     ExtAIntHnd.noEvent
        MOVEM.L   D0/A0,-(SP)
        MOVEA.W   #ioDrvrEvt,A0
        ASL.W     #8,D0                         ; the event message: status, changed bits, and the reference number of the input driver
        MOVE.B    D1,D0
        SWAP      D0
        MOVE.W    dCtlRefNum(A3),D0
        _PostEvent
        MOVEM.L   (SP)+,D0/A0
        ; A bug: if a break and the CTS line change in the same status, the handler sees only the
        ; break. ExtABInt keeps the new status, thus no later interrupt shows the change of CTS.
        ; svCTSFlag stays incorrect until CTS changes again. The patch of Apple has the same code.
ExtAIntHnd.noEvent:
        TST.B     D1                            ; bit 7: a break starts or ends
        BMI.S     ExtAIntHnd.extBreak
        LSL.B     #2,D0                         ; bit 5 (CTS) goes to bit 7
        SMI       svCTSFlag(A2)
        ; After 80 changes in the same tick, the handler turns off the interrupt for the CTS line.
        ; Only the source of Apple gives the cause: the code finds a clock signal on the handshake
        ; line
        ; (PatchPlusROM.a:6190-6191).
        CMPI.W    #80,svHSCount(A2)
        BCS.S     ExtAIntHnd.sameClock
        MOVEQ     #-$80,D0                      ; only a break causes an interrupt after this
        MOVEQ     #$F,D1                        ; SCC register 15
        BSR.W     CtlSet
ExtAIntHnd.sameClock:
        MOVE.L    Ticks,D2                      ; the count starts again for each tick
        CMP.L     svLastTime(A2),D2
        BEQ.S     ExtAIntHnd.count
        MOVE.L    D2,svLastTime(A2)
        CLR.W     svHSCount(A2)
ExtAIntHnd.count:
        ADDQ.W    #1,svHSCount(A2)
        BRA.W     ContOut1                      ; the output can continue if CTS lets it
ExtAIntHnd.extBreak:
        TST.B     D0                            ; does the break start?
        BMI.S     ExtAIntHnd.breakOn
        MOVE.B    sccData(A0),D0                ; it ends: read the zero byte that the break made, and discard it
        RTS
ExtAIntHnd.breakOn:
        MOVEQ     #breakRecd,D0
        TST.B     svReadCmd(A2)
        BNE.S     RdReqDone                     ; stop the read request
        RTS
        DC.W      $0000                         ; fills the block to a multiple of 4
