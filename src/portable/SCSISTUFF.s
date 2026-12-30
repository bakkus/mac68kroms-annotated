; SCSISTUFF.s
; SCSI Manager (OS/SCSIMgr/SCSIMgrOld.a)
; $006A96-$007316
;
; The SCSI Manager gives commands and data to the devices on the SCSI bus, through the 53C80 chip.
; It knows no blocks. The drivers of the disks do that, and SCSIBoots.s loads them. In this machine
; the manager also switches the power of the internal hard disk on and off.
;
; SCSI CALLS. All calls go through one trap, _SCSIDispatch, with a selector on the stack. SCSIMgr
; gets the address of the routine from a table in RAM, at the start of the block at SCSIGlobals. The
; block also has G_State, which is 1 while a program has the bus. One operation has these calls:
;
;     SCSIGet          reserve the manager with G_State, switch the internal disk on, then get the
;                      bus from the other devices
;     SCSISelect       select a device by its ID
;     SCSICmd          send the bytes of the command
;     SCSIRead, SCSIWrite, SCSIRBlind or SCSIWBlind: move the data, if the command has data
;     SCSIComplete     get the status byte and the message byte, and set G_State to 0
;
; An error in SCSISelect or SCSICmd also sets G_State to 0. An error in SCSIRead or SCSIWrite does
; not do this. InitSCSIMgr, which the start-up code calls, makes the block. It also reads 2 IDs from
; the parameter RAM: that of the Macintosh and that of the internal disk. If the 2 bytes are not
; correct, it writes the IDs 7 and 0 there.
;
; THE POWER OF THE DISK. SCSIGet and DoSpinDown send the power chip a command to switch the disk on
; or off. LastHd in the variables of the Power Manager is the time of the last use. It is 0 from
; SCSIGet to SCSIComplete, and also after DoSpinDown. IdleMind compares it with Ticks. After the
; time in HDTime without use, it calls DoSpinDown through HDvector. SleepTask is the element of
; the manager in the sleep queue. It refuses a request for sleep while G_State is 1, and switches
; the disk off before sleep.
;
; PHASES. After the selection, the device controls the sequence. It shows with 3 signals which type
; of byte comes next (the phase), and sets REQ for each byte. For a command, a status or a message,
; the code writes the phase that it wants into the chip, and waits for REQ, for a maximum of 256 ms.
; Then CheckPhase compares the 2 phases. If they are different, the result is scPhaseErr.
;
; SCSIComplete wants the status phase. In a different phase, CyclePhase moves bytes without a
; use, until the status phase comes. If REQ does not come in 256 ms, SCSIComplete tries again until
; the time limit of the caller.
;
; DATA. The caller of SCSIRead or SCSIWrite gives a small program, the TIB. Each instruction has a
; word for the operation and 2 longs, usually the address and the number of bytes. There are 8
; operations, from scInc to scComp. DataXfer moves the data of one instruction.
;
; A polled transfer examines the chip before each byte. A blind transfer waits only for the first
; byte. After that, the hardware stops the processor at each access until the chip is ready. The
; blind read and the blind write move blocks of 64 bytes with MOVEP.L. This instruction makes 4
; accesses to the chip for each long. The chip is at SCSIBase ($F90000). SCSIDMA and SCSIHsk have
; the same address for the data, $F90200. A write goes to the address + 1.
;
; THE BUS ERROR. If a byte does not come in time in a blind transfer, the hardware gives a bus
; error. DataXfer puts SCSIBusErr into the vector before it moves data. At the end it writes the
; address of the system there again. The second error of a transfer goes to FinishErr. It gives
; scBusTOErr, or scPhaseErr if the device changed the phase. The first error must try the access
; again. This works on a 68020, but on the 68000 of this machine the RTE does not remove the full
; frame.
;
; FAULTS. InitSCSIMgr, DoSCSIGet, NewSCSIRead, DoSCSIComplete, DataXfer and SCSIBusErr have
; faults.

;---------------------------------------------------------------------------------------------------
; InitSCSIMgr                                                                               $006A96
;
; Starts the SCSI Manager. It makes the block of global variables in the system heap, with a table
; of 24 addresses of routines. Then it gets 2 SCSI IDs from the parameter RAM: that of this
; Macintosh, and that of the internal disk. At the end it resets the SCSI bus, if a bit of the
; parameter RAM does not forbid it.
;
; It also makes the element of the SCSI Manager in the sleep queue, and gives the address of
; DoSpinDown to the Power Manager, which switches the internal disk off after a time without use.
; The table is in RAM, and SCSIMgr reads it for each call. Thus a patch can replace one routine of
; the manager.
;
; In:    none
; Out:   SCSIGlobals
;        SCSIDrvrs  only the bit of this Macintosh is 1, and the startup code ignores this ID
;        SCSIPoll   the SCSI ID of the internal disk
; Uses:  D0-D2, A0, A1
; Apple: OS/SCSIMgr/SCSIMgrInit.a:161-486 (a later version)
; Map:   SCSISTUFF and INITSCSIMGR
;---------------------------------------------------------------------------------------------------
InitSCSIMgr:
SCSISTUFF:
        MOVEQ     #scgSize,D0
        _NewPtrSysClear
        BNE.W     InitSCSIMgr.InitSCSIDone      ; no memory: there is no SCSI Manager
        MOVE.L    A0,SCSIGlobals
        MOVEQ     #SleepqSize,D0
        _NewPtrSysClear
        BNE.W     InitSCSIMgr.InitSCSIDone      ; no memory: the table of addresses stays empty
        MOVEA.L   A0,A1
        MOVEA.L   SCSIGlobals,A0                ; the _NewPtr changed A0
        MOVE.L    A1,scgSleepElement(A0)
        MOVE.L    D7,-(SP)
        MOVEQ     #0,D7                         ; D7 = 0, for all moves of a zero
        ; Make the table of addresses, the first 96 bytes of the block.
        MOVEQ     #24-1,D1
        LEA       OffsetTbl_SCSIMgr(PC),A1
        MOVE.L    A1,D0                         ; the offsets are from the start of the table in the ROM
InitSCSIMgr.MakeJmpTbl:
        MOVEQ     #0,D2
        MOVE.W    (A1)+,D2
        ADD.L     D0,D2
        MOVE.L    D2,(A0)+
        DBF       D1,InitSCSIMgr.MakeJmpTbl
        ; Read bytes 2 and 3 of the parameter RAM. In each byte bits 0 to 2 are an ID, and bits 3 to
        ; 6 must be 1001.
        ; If not, the bytes are not correct. Then this Macintosh gets ID 7, and the disk ID 0.
        MOVE.W    D7,-(SP)                      ; 2 bytes on the stack
        MOVEA.L   SP,A0
        MOVE.L    #scgIDsPRAM,D0
        _ReadXPRam
        MOVE.W    (SP),D0
        ANDI.W    #$7878,D0
        CMPI.W    #$4848,D0
        BEQ.S     InitSCSIMgr.GotID             ; correct
        MOVE.W    #$100*($48+scDefaultID)+$48,(SP) ; ID 7, ID 0, and the test bits
        MOVEA.L   SP,A0
        MOVE.L    #scgIDsPRAM,D0
        _WriteXPRam
InitSCSIMgr.GotID:
        MOVE.W    (SP),D0
        ANDI.W    #$707,D0                      ; the 2 IDs
        MOVE.B    D0,SCSIPoll                   ; LoadDrivers.s, WaitForInternal.s and MISCMGR.s read this ID
        LSR.W     #8,D0                         ; the ID of this Macintosh
        MOVEQ     #1,D1
        LSL.B     D0,D1                         ; D1 = the bit for this ID
        MOVEA.L   SCSIGlobals,A0
        MOVE.B    D1,G_ID(A0)
        MOVE.B    D1,SCSIDrvrs
        ; The limit is for the time until a device answers to SCSISelect.
        MOVE.W    #250,scgSelectTime(A0)        ; 250 ms
        ; The part for the Power Manager.
        MOVE.L    A2,-(SP)
        MOVEA.L   A0,A2
        PEA       DoSpinDown(PC)                ; the address goes through the stack into HDvector
        MOVEA.L   PmgrBase,A0
        MOVE.L    (SP)+,HDvector(A0)
        MOVEA.L   A2,A0                         ; the SCSI Manager globals again
        MOVEA.L   scgSleepElement(A0),A0
        MOVE.L    D7,(A0)                       ; its link
        MOVE.W    #slpQType,qType(A0)
        PEA       SleepTask(PC)
        MOVE.L    (SP)+,SleepqProc(A0)
        MOVE.L    D7,SleepqFlags(A0)            ; 4 bytes, but the field has 2: the last 2 bytes are after the block
        _SleepQInstall                          ; add the element to the sleep queue
        MOVEA.L   A2,A0
        MOVEA.L   (SP)+,A2
        BTST      #$F,(SP)                      ; bit 7 of byte 2: on memory, BTST uses the bit number modulo 8
        BNE.S     InitSCSIMgr.skip              ; 1 = no reset at the start
        ; SCSIReset. The 2 bytes of the parameter RAM stay on the stack. They are the space for the
        ; result.
        CLR.W     -(SP)                         ; scsiReset
        _SCSIDispatch
InitSCSIMgr.skip:
        ADDQ.L    #2,SP                         ; remove the result
        MOVE.L    (SP)+,D7
InitSCSIMgr.InitSCSIDone:
        RTS

;---------------------------------------------------------------------------------------------------
; SCSIMgr                                                                                   $006B54
;
; The trap _SCSIDispatch: the SCSI Manager. A word on the stack selects the routine. Programs call
; SCSIGet, SCSISelect, SCSICmd, then SCSIRead or SCSIWrite, and at the end SCSIComplete.
;
; The code from here to SCSIStdExit has all the routines that a program can call. SCSIMgr saves the
; registers and makes a frame, and each routine starts with these registers. Each one puts its
; result, if it has one, in the frame and goes to SCSIStdExit with the number of argument bytes in
; D0.
;
; In:    4(SP).W  selector, 0 to 13
;        6(SP)    arguments of the routine, then 2 bytes for the result
; Out:   the result: 0, an error code, or 2 chip registers. The routine removes the selector and the
;        arguments.
; Uses:  D0, D1, A0, A1
; Apple: OS/SCSIMgr/SCSIMgrOld.a:205-693 (a later version)
; Doc:   Inside Macintosh: Devices, SCSI Manager
;---------------------------------------------------------------------------------------------------
SCSIMgr:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVE.W    (SP)+,D0                      ; selector
        MOVE.L    A0,-(SP)
        CMPI.W    #scsiMsgOut+1,D0              ; the table has 24 entries, but the last 10 are not in use
        BCC.W     Unimplemented                 ; selector too large: system error
        LINK.W    A6,#-scBusErrCount            ; space for DataXfer: the vector and a counter
        MOVEM.L   D2-D7/A2-A4,-(SP)
        MOVEA.L   SCSIBase,A3
        MOVEA.L   SCSIGlobals,A4
        MOVEQ     #0,D7
        MOVEQ     #0,D4
        MOVE.W    D0,D1                         ; D1 = selector, for the routines with 2 selectors
        LSL.W     #2,D0
        MOVEA.L   0(A4,D0.W),A0                 ; from the table in RAM
        ; Registers: A3 = SCSI chip (5380), A4 = global variables, A6 = frame (8(A6) is the last
        ;            argument), D7 = 0, D4 = 0.
        JMP       (A0)
OffsetTbl_SCSIMgr:
        DC.W      DoSCSIReset-OffsetTbl_SCSIMgr ; 0   SCSIReset
        DC.W      DoSCSIGet-OffsetTbl_SCSIMgr   ; 1   SCSIGet
        DC.W      DoSCSISelect-OffsetTbl_SCSIMgr ; 2   SCSISelect
        DC.W      DoSCSICmd-OffsetTbl_SCSIMgr   ; 3   SCSICmd
        DC.W      DoSCSIComplete-OffsetTbl_SCSIMgr ; 4   SCSIComplete
        DC.W      NewSCSIRead-OffsetTbl_SCSIMgr ; 5   SCSIRead
        DC.W      NewSCSIWrite-OffsetTbl_SCSIMgr ; 6   SCSIWrite
        DC.W      DoSCSIInstall-OffsetTbl_SCSIMgr ; 7   SCSIInstall
        DC.W      NewSCSIRBlind-OffsetTbl_SCSIMgr ; 8   SCSIRBlind
        DC.W      NewSCSIWBlind-OffsetTbl_SCSIMgr ; 9   SCSIWBlind
        DC.W      DoSCSIStat-OffsetTbl_SCSIMgr  ; 10  SCSIStat
        DC.W      DoSCSISelect-OffsetTbl_SCSIMgr ; 11  SCSISelAtn
        DC.W      DoSCSIMsgIn-OffsetTbl_SCSIMgr ; 12  SCSIMsgIn
        DC.W      DoSCSIMsgOut-OffsetTbl_SCSIMgr ; 13  SCSIMsgOut
        DC.W      Unimplemented-OffsetTbl_SCSIMgr ; 14 to 23: SCSIMgr stops these before it reads the table
        DC.W      Unimplemented-OffsetTbl_SCSIMgr
        DC.W      Unimplemented-OffsetTbl_SCSIMgr
        DC.W      Unimplemented-OffsetTbl_SCSIMgr
        DC.W      Unimplemented-OffsetTbl_SCSIMgr
        DC.W      Unimplemented-OffsetTbl_SCSIMgr
        DC.W      Unimplemented-OffsetTbl_SCSIMgr
        DC.W      Unimplemented-OffsetTbl_SCSIMgr
        DC.W      Unimplemented-OffsetTbl_SCSIMgr
        DC.W      Unimplemented-OffsetTbl_SCSIMgr

;---------------------------------------------------------------------------------------------------
; Unimplemented                                                                             $006BB0
;
; A selector that has no routine: system error 12. The routine does not return.
;
; In:    none
; Out:   does not return
; Uses:  D0
;---------------------------------------------------------------------------------------------------
Unimplemented:
        MOVEQ     #dsCoreErr,D0
        _SysError
Unimplemented.forever:
        BRA.S     Unimplemented.forever         ; it is not safe to continue

;---------------------------------------------------------------------------------------------------
; DoSCSIInstall                                                                             $006BB6
;
; SCSIInstall: it has no work, and its result space does not change.
;
; In:    none
; Out:   none
; Uses:  D0, D2-D7, A0, A2-A4, A6. D2-D7, A2-A4 and A6 get the values that SCSIMgr saved
;---------------------------------------------------------------------------------------------------
DoSCSIInstall:
        BRA.S     NoByteExit

;---------------------------------------------------------------------------------------------------
; DoSCSIStat                                                                                $006BB8
;
; FUNCTION SCSIStat: INTEGER. Gives 2 registers of the chip: the high byte is Bus and Status, the
; low byte is Current SCSI Bus Status.
;
; In:    A3.L  SCSI chip
; Out:   ssaResult(A6).W  the 2 registers
; Uses:  D0, D2-D7, A0, A2-A4, A6. D2-D7, A2-A4 and A6 get the values that SCSIMgr saved
;---------------------------------------------------------------------------------------------------
DoSCSIStat:
        MOVE.B    sBSR(A3),ssaResult(A6)
        MOVE.B    sCSR(A3),ssaResult+1(A6)
        BRA.S     NoByteExit

;---------------------------------------------------------------------------------------------------
; DoSCSIReset                                                                               $006BC6
;
; FUNCTION SCSIReset: OSErr. Resets the bus and all devices on it. The bus is then free for the next
; program. NoByteExit is the end of SCSIReset, SCSIGet, SCSIStat and SCSIInstall.
;
; In:    D7.L  0
;        A3.L  SCSI chip
;        A4.L  global variables
; Out:   srsetResult(A6).W  0
; Uses:  D0, D2-D7, A0, A2-A4, A6. D2-D7, A2-A4 and A6 get the values that SCSIMgr saved
;---------------------------------------------------------------------------------------------------
DoSCSIReset:
        BSR.W     SCSIBusReset
        MOVE.W    D7,srsetResult(A6)            ; the result is always 0
        MOVE.B    D7,G_State(A4)
NoByteExit:
        MOVEQ     #0,D0                         ; no argument bytes
        BRA.W     SCSIStdExit

;---------------------------------------------------------------------------------------------------
; DoSCSIGet                                                                                 $006BD8
;
; FUNCTION SCSIGet: OSErr. Gets the bus for the caller. If the bit scBusy of G_State is 1, the
; result is scMgrBusyErr immediately. If not, the routine switches the power of the internal disk
; on, and then gets the bus from the other devices.
;
; It also sets LastHd to 0. The Power Manager does not switch the disk off while LastHd is 0.
; SCSIComplete writes the current time there. If SCSIGet gives scArbNBErr, or SCSISelect or SCSICmd
; has an error, a program does not call SCSIComplete. Then LastHd stays 0, and the disk stays on
; until the next SCSIComplete.
;
; In:    A4.L  global variables
;        D7.L  0
; Out:   sgtResult(A6).W  0, scMgrBusyErr, or scArbNBErr
; Uses:  D0-D7, A0, A2-A4, A6. D2-D7, A2-A4 and A6 get the values that SCSIMgr saved
; Name:  Apple, SCSIMgrOld.a:315
;---------------------------------------------------------------------------------------------------
DoSCSIGet:
        BSET      #scBusy,G_State(A4)           ; one instruction for the test and the change: an interrupt cannot come between them
        BEQ.S     DoSCSIGet.free                ; free
        MOVEQ     #scMgrBusyErr,D0
        BRA.S     DoSCSIGet.exit
DoSCSIGet.free:
        MOVEA.L   PmgrBase,A0
        MOVE.L    D7,LastHd(A0)                 ; stop the time of the disk
        ; Send the power chip the command to switch the disk on. The byte is the high byte of the
        ; word at hdpData. The code does not look at the result, and does not wait for the disk.
        LINK.W    A6,#hdpBlock
        LEA       hdpBlock(A6),A0
        MOVE.W    #powerCntl,(A0)
        MOVE.W    #1,pmLength(A0)               ; 1 byte to send
        MOVE.W    #hdOn*$100,hdpData(A6)
        PEA       hdpData(A6)
        MOVE.L    (SP)+,pmSBuffer(A0)
        MOVE.L    D7,pmRBuffer(A0)              ; no reply
        _PMgrOp
        UNLK      A6
        BSR.W     Arbitrate
        BEQ.S     DoSCSIGet.exit                ; no error
        MOVE.B    D7,G_State(A4)
DoSCSIGet.exit:
        MOVE.W    D0,sgtResult(A6)
        BRA.S     NoByteExit

;---------------------------------------------------------------------------------------------------
; DoSCSISelect                                                                              $006C24
;
; FUNCTION SCSISelect (targetID: INTEGER): OSErr, and SCSISelAtn. Selects a device. SCSISelAtn also
; sets the ATN signal, which tells the device that a message comes.
;
; In:    D1.W  selector
;        sslTarget(A6).W  SCSI ID of the device
;        scgSelectTime    time limit in ms
; Out:   sslResult(A6).W  0, or scCommErr. After an error G_State is 0, but the SCSIGet
; Uses:  D0-D7, A0, A2-A4, A6. D2-D7, A2-A4 and A6 get the values that SCSIMgr saved
;---------------------------------------------------------------------------------------------------
DoSCSISelect:
        MOVEQ     #0,D0
        MOVE.W    sslTarget(A6),D0
        CMPI.W    #scsiSelAtn,D1
        BNE.S     DoSCSISelect.noATN
        BSET      #$1F,D0                       ; bit 31 = with ATN
DoSCSISelect.noATN:
        MOVE.W    scgSelectTime(A4),D6          ; 250, from InitSCSIMgr
        BSR.W     Select
        BEQ.S     DoSCSISelect.exit
        MOVE.B    D7,G_State(A4)                ; no device: release the bus
DoSCSISelect.exit:
        MOVE.W    D0,sslResult(A6)
        MOVEQ     #2,D0                         ; 2 argument bytes
        BRA.W     SCSIStdExit

;---------------------------------------------------------------------------------------------------
; DoSCSICmd                                                                                 $006C4C
;
; FUNCTION SCSICmd (buffer: Ptr; count: INTEGER): OSErr. Sends a command block to the device.
;
; In:    scdBuffer(A6).L  address of the bytes
;        scdCount(A6).W   number of bytes, not 0
;        D7.L  0
; Out:   scdResult(A6).W  0, or an error of SendCMD_SCSISTUFF. After an error G_State is 0, but the
;        device
;                         can have the bus
; Uses:  D0-D7, A0, A2-A4, A6. D2-D7, A2-A4 and A6 get the values that SCSIMgr saved
;---------------------------------------------------------------------------------------------------
DoSCSICmd:
        MOVEA.L   scdBuffer(A6),A2
        MOVE.W    scdCount(A6),D2               ; number of bytes
        BSR.W     SendCMD_SCSISTUFF
        BEQ.S     DoSCSICmd.exit
        MOVE.B    D7,G_State(A4)                ; error: release the bus
DoSCSICmd.exit:
        MOVE.W    D0,scdResult(A6)
        MOVEQ     #6,D0                         ; 6 argument bytes
        BRA.W     SCSIStdExit

;---------------------------------------------------------------------------------------------------
; NewSCSIWBlind                                                                             $006C68
;
; The start of SCSIWBlind. Bit 15 of D4 tells DataXfer not to look before each byte (Apple:
; blind). NewSCSIWrite follows and sets the direction.
;
; In:    D4.L  0
;        srwTIB(A6).L  address of the first instruction of the TIB
; Out:   srwResult(A6).W  the result
; Uses:  D0-D7, A0-A4, A6. D2-D7, A2-A4 and A6 get the values that SCSIMgr saved
; Name:  Apple, SCSIMgrOld.a:481
;---------------------------------------------------------------------------------------------------
NewSCSIWBlind:
        BSET      #$F,D4

;---------------------------------------------------------------------------------------------------
; NewSCSIWrite                                                                              $006C6C
;
; The start of SCSIWrite. The low byte of D4 becomes $FF = write. DataXfer starts the DMA mode
; of the chip for each write instruction of the TIB.
;
; In:    D4.W  $8000 for SCSIWBlind, or 0
;        srwTIB(A6).L  address of the first instruction of the TIB
; Out:   srwResult(A6).W  the result
; Uses:  D0-D7, A0-A4, A6. D2-D7, A2-A4 and A6 get the values that SCSIMgr saved
; Name:  Apple, SCSIMgrOld.a:494
;---------------------------------------------------------------------------------------------------
NewSCSIWrite:
        ST        D4
        BRA.S     SCSIRunTIB

;---------------------------------------------------------------------------------------------------
; NewSCSIRBlind                                                                             $006C70
;
; The start of SCSIRBlind: a read operation without a look before each byte. NewSCSIRead follows.
;
; In:    D4.L  0
;        srwTIB(A6).L  address of the first instruction of the TIB
; Out:   srwResult(A6).W  the result
; Uses:  D0-D7, A0-A4, A6. D2-D7, A2-A4 and A6 get the values that SCSIMgr saved
; Name:  Apple, SCSIMgrOld.a:497
;---------------------------------------------------------------------------------------------------
NewSCSIRBlind:
        BSET      #$F,D4

;---------------------------------------------------------------------------------------------------
; NewSCSIRead                                                                               $006C74
;
; FUNCTION SCSIRead, SCSIRBlind, SCSIWrite, SCSIWBlind (tibPtr: Ptr): OSErr. Moves data as a small
; program tells it. This program is the TIB: a list of instructions of 10 bytes, each with an
; operation code and 2 parameters. The operations are scInc to scComp. scComp compares the bytes of
; the device with bytes in memory.
;
; SCSIRead and SCSIRBlind start here. They start the DMA mode of the chip one time for the full TIB.
; The write operations come in at SCSIRunTIB.
;
; In:    D4.W  bit 15 = 1: blind
;        D7.L  0
;        A3.L  SCSI chip
;        srwTIB(A6).L  address of the first instruction of the TIB
; Out:   srwResult(A6).W  0, scBadparmsErr, or an error of DataXfer
; Uses:  D0-D7, A0-A4, A6. D2-D7, A2-A4 and A6 get the values that SCSIMgr saved
; Name:  Apple, SCSIMgrOld.a:500
; Apple: OS/SCSIMgr/SCSIMgrOld.a:500-593 (a later version)
; Doc:   Inside Macintosh: Devices, SCSI Manager
;---------------------------------------------------------------------------------------------------
NewSCSIRead:
        MOVE.B    D7,D4                         ; low byte 0 = read
        MOVE.B    #iIO,sTCR+1(A3)               ; the phase Data In: the device sends
        MOVE.B    #iDMA,sMR+1(A3)
        MOVE.B    D7,sIDMArx+1(A3)              ; any write here starts the DMA read
SCSIRunTIB:
        MOVEQ     #bDMAR,D3                     ; D3 is this bit number, and also the shift count for 64-byte blocks
        MOVEA.L   srwTIB(A6),A1                 ; A1 = the instruction
        BRA.S     NewSCSIRead.exec
NewSCSIRead.c_compare:
        MOVE.B    #1,D4                         ; scComp: 1 = compare. D4 stays 1 for all instructions after this one
        ; scInc: move the data, then add the count to the address in the TIB. A loop thus gets the
        ; next block each time.
NewSCSIRead.c_inc:
        BSR.W     DataXfer
        BNE.S     NewSCSIRead.data_end
        ADD.L     D2,scParam1(A1)               ; the TIB of the caller changes
NewSCSIRead.next_cmd:
        ADDA.W    #scSize,A1                    ; scNop comes here
NewSCSIRead.exec:
        MOVE.W    (A1),D0                       ; the next instruction
        MOVEA.L   scParam1(A1),A2               ; usually an address
        MOVE.L    scParam2(A1),D2               ; usually a number of bytes
        CMPI.W    #scComp,D0
        BHI.S     NewSCSIRead.c_badop           ; not an operation. A negative number too
        ADD.W     D0,D0                         ; 2 bytes for each BRA.S
        JMP       NewSCSIRead.JmpTable(PC,D0.W)
NewSCSIRead.JmpTable:
        BRA.S     NewSCSIRead.c_badop           ; 0 is not an operation
        BRA.S     NewSCSIRead.c_inc             ; scInc
        BRA.S     NewSCSIRead.c_noinc           ; scNoInc
        BRA.S     NewSCSIRead.c_add             ; scAdd
        BRA.S     NewSCSIRead.c_move            ; scMove
        BRA.S     NewSCSIRead.c_loop            ; scLoop
        BRA.S     NewSCSIRead.next_cmd          ; scNop
        BRA.S     NewSCSIRead.c_stop            ; scStop
        BRA.S     NewSCSIRead.c_compare         ; scComp
NewSCSIRead.c_badop:
        MOVEQ     #scBadparmsErr,D0
        BRA.S     NewSCSIRead.data_end
NewSCSIRead.c_noinc:
        BSR.W     DataXfer                      ; scNoInc: move the data, the address stays the same
        BNE.S     NewSCSIRead.data_end
        BRA.S     NewSCSIRead.next_cmd
NewSCSIRead.c_add:
        ADD.L     D2,(A2)                       ; scAdd: add a number to a long in memory
        BRA.S     NewSCSIRead.next_cmd
NewSCSIRead.c_move:
        MOVEA.L   D2,A0                         ; scMove: copy a long to the address in parameter 2
        MOVE.L    (A2),(A0)
        BRA.S     NewSCSIRead.next_cmd
        ; scLoop: count down and go back (parameter 1 is the distance). When the count comes to 0,
        ; the next instruction follows. A count of 0 at the start is an error: it causes 2^32 cycles
        ; of the loop. Apple's 1994 source has a test for 0 (SCSIMgrOld.a:571-578).
NewSCSIRead.c_loop:
        SUBQ.L    #1,D2
        BEQ.S     NewSCSIRead.next_cmd          ; completed: the next instruction
        MOVE.L    D2,scParam2(A1)               ; the TIB of the caller changes
        ADDA.L    A2,A1                         ; to the first instruction of the loop
        BRA.S     NewSCSIRead.exec
NewSCSIRead.c_stop:
        MOVEQ     #0,D0                         ; scStop
        ; The end of the TIB, or an error. D0 = result.
NewSCSIRead.data_end:
        MOVE.B    D7,sMR+1(A3)                  ; DMA mode off
        MOVE.B    D7,sICR+1(A3)                 ; release the data signals
        MOVE.W    D0,srwResult(A6)
        MOVEQ     #4,D0                         ; 4 argument bytes
        BRA.W     SCSIStdExit

;---------------------------------------------------------------------------------------------------
; DoSCSIComplete                                                                            $006CFE
;
; FUNCTION SCSIComplete (VAR stat, message: INTEGER; wait: LONGINT): OSErr. Ends an operation: it
; gets the status byte and the message byte from the device. If the device is in a different phase,
; the routine removes or sends bytes until the status comes. Then the result is scComplPhaseErr.
;
; At the end G_State is always 0. After an error, the device can have the bus. The current time goes
; to LastHd. From there the Power Manager counts the time until it switches the internal disk off.
;
; In:    scoWait(A6).L     time limit in ticks
;        scoStat(A6).L     address for the status
;        scoMessage(A6).L  address for the message
;        D7.L  0
;        A3.L  SCSI chip
;        A4.L  global variables
; Out:   scoResult(A6).W  0, scComplPhaseErr, scCommErr or scPhaseErr
; Uses:  D0-D7, A0-A4, A6. D2-D7, A2-A4 and A6 get the values that SCSIMgr saved
;---------------------------------------------------------------------------------------------------
DoSCSIComplete:
        MOVE.W    D7,-(SP)                      ; (SP) = result: no error
        MOVE.B    D7,sMR+1(A3)                  ; DMA mode off
        MOVE.L    Ticks,D4
        ADD.L     scoWait(A6),D4                ; D4 = the time limit, in ticks
DoSCSIComplete.chkStatus:
        MOVEQ     #0,D2
        BSR.W     GetStat
        BEQ.S     DoSCSIComplete.gotStatus
        CMPI.B    #scPhaseErr,D0
        BNE.S     DoSCSIComplete.checkTime      ; scCommErr: no REQ, or REQ stays on
        BSR.W     CyclePhase                    ; the device is in a different phase
        BEQ.S     DoSCSIComplete.checkTime
        MOVE.W    D0,(SP)                       ; keep this error, also if the status comes after this
DoSCSIComplete.checkTime:
        CMP.L     Ticks,D4
        BHI.S     DoSCSIComplete.chkStatus      ; try again
        MOVE.W    D0,(SP)                       ; no more time: the result is D0, also if it is 0
        BRA.S     DoSCSIComplete.completeDone
DoSCSIComplete.gotStatus:
        MOVEA.L   scoStat(A6),A1                ; address for the status
        MOVE.W    D2,(A1)
        ; If the message does not come, the error of GetMsg is the result.
        BSR.W     GetMsg
        BEQ.S     DoSCSIComplete.gotMsg
        MOVE.W    D0,(SP)
        BRA.S     DoSCSIComplete.completeDone
DoSCSIComplete.gotMsg:
        MOVEA.L   scoMessage(A6),A1             ; address for the message
        MOVE.W    D2,(A1)
DoSCSIComplete.completeDone:
        MOVE.W    (SP)+,scoResult(A6)
        MOVEA.L   PmgrBase,A0
        MOVE.L    Ticks,LastHd(A0)              ; the last use of the disk
        MOVE.B    D7,G_State(A4)                ; release the bus
        MOVEQ     #12,D0                        ; 12 argument bytes
        BRA.S     SCSIStdExit

;---------------------------------------------------------------------------------------------------
; DoSCSIMsgIn                                                                               $006D58
;
; FUNCTION SCSIMsgIn (VAR message: INTEGER): OSErr. Gets a message byte from the device.
;
; In:    smiMessage(A6).L  address for the message
; Out:   smiResult(A6).W  0, or an error of GetMsg. Then there is no message
; Uses:  D0-D7, A0-A4, A6. D2-D7, A2-A4 and A6 get the values that SCSIMgr saved
;---------------------------------------------------------------------------------------------------
DoSCSIMsgIn:
        BSR.W     GetMsg
        BNE.S     DoSCSIMsgIn.exit
        MOVEA.L   smiMessage(A6),A1             ; address for the message
        MOVE.W    D2,(A1)
DoSCSIMsgIn.exit:
        MOVE.W    D0,smiResult(A6)
        MOVEQ     #4,D0                         ; 4 argument bytes
        BRA.S     SCSIStdExit

;---------------------------------------------------------------------------------------------------
; DoSCSIMsgOut                                                                              $006D6C
;
; FUNCTION SCSIMsgOut (message: INTEGER): OSErr. Sends a message byte to the device. SCSIStdExit is
; the end of all calls of the manager.
;
; In:    smoMessage(A6).W  the message
; Out:   smoResult(A6).W  0, or an error of SendMsg
; Uses:  D0-D7, A0, A2-A4, A6. D2-D7, A2-A4 and A6 get the values that SCSIMgr saved
;---------------------------------------------------------------------------------------------------
DoSCSIMsgOut:
        MOVE.W    smoMessage(A6),D2
        BSR.W     SendMsg
        MOVE.W    D0,smoResult(A6)
        MOVEQ     #2,D0                         ; 2 argument bytes
SCSIStdExit:
        MOVEM.L   (SP)+,D2-D7/A2-A4             ; the registers of the caller
        UNLK      A6
        MOVEA.L   (SP)+,A0                      ; return address
        ADDA.W    D0,SP                         ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; DoSpinDown                                                                                $006D86
;
; Switches the power of the internal disk off. The Power Manager calls it through HDvector, when the
; disk had no use for the time in HDTime. SleepTask calls it before sleep.
;
; In:    none
; Out:   LastHd  0, if the power chip gives no error: the disk is off, and its time stops
; Uses:  D0, A0
; Name:  Apple, SCSIMgrHW.a:102
; Apple: OS/SCSIMgr/SCSIMgrHW.a:102-121
;---------------------------------------------------------------------------------------------------
DoSpinDown:
        LINK.W    A6,#hdpBlock
        LEA       hdpBlock(A6),A0
        MOVE.W    #powerCntl,(A0)
        MOVE.W    #1,pmLength(A0)               ; 1 byte to send
        MOVE.W    #hdOff*$100,hdpData(A6)       ; bit 7 = 0: off
        PEA       hdpData(A6)
        MOVE.L    (SP)+,pmSBuffer(A0)
        ; The SCSI Manager keeps 0 in D7, but here D7 is the register of the caller. This has no
        ; effect, because this command has no reply.
        MOVE.L    D7,pmRBuffer(A0)
        _PMgrOp
        TST.W     D0
        BNE.S     DoSpinDown.exit               ; an error: SystemTask tries again
        MOVEA.L   PmgrBase,A0
        CLR.L     LastHd(A0)
DoSpinDown.exit:
        UNLK      A6
        RTS

;---------------------------------------------------------------------------------------------------
; SleepTask                                                                                 $006DBC
;
; The routine of the SCSI Manager in the sleep queue. It refuses a request for sleep while a program
; has the bus. Before sleep it switches the internal disk off, also if a program has the bus.
;
; The next SCSIGet switches the disk on again. Thus there is no work after the machine wakes up.
;
; In:    D0.W  SleepRequest, SleepDemand, SleepNow or a different number
; Out:   D0.L  0. If the bus is in use at a request, or for a different number, D0 does not change
; Uses:  D0, A0
; Name:  Apple, SCSIMgrHW.a:130
; Apple: OS/SCSIMgr/SCSIMgrHW.a:130-150
;---------------------------------------------------------------------------------------------------
SleepTask:
        MOVE.L    A1,-(SP)
        CMPI.W    #SleepDemand,D0
        BEQ.S     SleepTask.spin
        CMPI.W    #SleepNow,D0
        BEQ.S     SleepTask.spin
        CMPI.W    #SleepRequest,D0
        BNE.S     SleepTask.noChange            ; the machine wakes up, or a request is off
        MOVEA.L   SCSIGlobals,A1
        TST.B     G_State(A1)
        BEQ.S     SleepTask.agree               ; no program has the bus
SleepTask.noChange:
        MOVEA.L   (SP)+,A1                      ; for a request, D0 = 1 tells: no sleep
        RTS
SleepTask.spin:
        MOVEA.L   PmgrBase,A1
        MOVEA.L   HDvector(A1),A1               ; DoSpinDown, or a different routine of a patch
        JSR       (A1)
SleepTask.agree:
        MOVEA.L   (SP)+,A1
        MOVEQ     #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; Arbitrate                                                                                 $006DEE
;
; Gets the SCSI bus from the other devices. The chip puts the ID of this Macintosh on the data bus,
; and then the device with the highest ID gets the bus. If a different device gets it, the routine
; tries again, without a limit for the number of tries.
;
; In:    D7.L  0
;        A3.L  SCSI chip
;        A4.L  global variables
; Out:   D0.L  0, or scArbNBErr if the chip cannot start in 256 ms. Z flag agrees
; Uses:  D0-D2, D5
; Name:  Apple, SCSIMgrOld.a:712
; Apple: OS/SCSIMgr/SCSIMgrOld.a:712-744
;---------------------------------------------------------------------------------------------------
Arbitrate:
        MOVE.B    G_ID(A4),sODR+1(A3)           ; the ID that the chip sends
Arbitrate.ArbRetry:
        MOVE.B    D7,sMR+1(A3)                  ; stop the attempt before
        MOVEQ     #0,D1
        MOVE.W    TimeSCSIDBHc,D1               ; the number of loops for 1 ms
        LSL.L     #8,D1                         ; 256 ms, in 2 words for 2 DBNE
        MOVE.L    D1,D5
        SWAP      D5
        MOVE.B    #iARB,sMR+1(A3)               ; the chip waits for a free bus and then tries to get it
Arbitrate.wait:
        BTST      #bAIP,sICR(A3)                ; does the attempt run?
        DBNE      D1,Arbitrate.wait
        DBNE      D5,Arbitrate.wait
        BNE.S     Arbitrate.ArbStarted          ; yes
        MOVE.B    D7,sMR+1(A3)
        MOVEQ     #scArbNBErr,D0
        RTS
Arbitrate.ArbStarted:
        BSR.W     busdelay                      ; wait until the signals are stable
        BTST      #bLA,sICR(A3)                 ; a different device got the bus
        BNE.S     Arbitrate.ArbRetry
        MOVEQ     #0,D0
        MOVEQ     #0,D2
        MOVE.B    sCDR(A3),D0                   ; all IDs
        MOVE.B    G_ID(A4),D2
        EOR.B     D2,D0                         ; without the ID of this Macintosh
        CMP.W     D0,D2
        BCS.S     Arbitrate.ArbRetry            ; there is a higher ID
        BTST      #bLA,sICR(A3)                 ; look again
        BNE.S     Arbitrate.ArbRetry
        MOVEQ     #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; Select                                                                                    $006E4A
;
; Selects a device on the SCSI bus and waits until it sets BSY.
;
; In:    D0.L  SCSI ID of the device. Bit 31 = 1: set the ATN signal
;        D6.W  time limit in ms
;        A3.L  SCSI chip
;        A4.L  global variables
; Out:   D0.L  0, or scCommErr if the device does not set BSY. Z flag agrees
; Uses:  D0-D5, A0
; Name:  Apple, SCSIMgrOld.a:754
; Apple: OS/SCSIMgr/SCSIMgrOld.a:754-791
;---------------------------------------------------------------------------------------------------
Select:
        LEA       sICR+1(A3),A0
        MOVEQ     #1,D1
        LSL.B     D0,D1                         ; D1 = bit of the device
        MOVE.L    D0,D3                         ; keep bit 31
        MOVE.B    #iSEL,(A0)
        BSR.W     busdelay
        MOVE.B    G_ID(A4),D2
        MOVE.B    D7,sTCR+1(A3)                 ; I/O = 0: this Macintosh controls the bus
        OR.B      D2,D1                         ; the bits of the 2 IDs
        MOVE.B    D1,sODR+1(A3)
        MOVE.B    #iBSY+iSEL+iDB,D4
        TST.L     D3
        BPL.S     Select.signals                ; without ATN
        ORI.B     #iATN,D4
Select.signals:
        MOVE.B    D4,(A0)                       ; SEL, BSY and the IDs
        MOVE.B    D7,sMR+1(A3)                  ; the arbitration is complete
        MOVE.B    D7,sSER+1(A3)                 ; no interrupt if a device selects this Macintosh
        BCLR      #3,D4                         ; iBSY off: the device must set BSY
        MOVE.B    D4,(A0)
        BSR.W     busdelay
        MOVE.W    D6,D1                         ; time limit
        BSR.W     wfbsy
        BNE.S     Select.noDevice               ; no device
        BSR.W     busdelay
        ANDI.B    #iBSY+iATN,D4                 ; SEL and the IDs off, ATN stays
        MOVE.B    D4,(A0)
        MOVEQ     #0,D0
        RTS
Select.noDevice:
        MOVE.B    D7,(A0)                       ; release all signals
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; SendCMD_SCSISTUFF                                                                         $006EA6
;
; Sends the bytes of a command block. The code makes the ACK signal for each byte.
;
; Each wait has a limit of 256 ms, also the wait for the first REQ.
;
; In:    A2.L  the bytes
;        D2.W  number of bytes, not 0
;        A3.L  SCSI chip
; Out:   D0.L  0, scCommErr (no REQ, or REQ stays on), or scPhaseErr (the device does not want a
;              command). Z flag agrees
; Uses:  D0-D2, D5, A2
; Name:  Apple, SCSIMgrOld.a:800 (SendCMD)
; Apple: OS/SCSIMgr/SCSIMgrOld.a:800-845. That version also waits for the end of the phase.
;---------------------------------------------------------------------------------------------------
SendCMD_SCSISTUFF:
        MOVE.B    #iCD,sTCR+1(A3)               ; the command phase
        BSR.W     wfREQ
        BNE.S     SendCMD_SCSISTUFF.SendCmdRts
        BSR.W     CheckPhase
        BNE.S     SendCMD_SCSISTUFF.SendCmdRts
        SUBQ.L    #1,D2
SendCMD_SCSISTUFF.NextCmdByte:
        MOVE.B    (A2)+,sODR+1(A3)
        MOVE.B    #iDB,sICR+1(A3)               ; send the byte
        BSR.W     wfREQ                         ; the device wants it
        BNE.S     SendCMD_SCSISTUFF.SendCmdRts
        MOVE.B    #iACK+iDB,sICR+1(A3)
        BSR.W     wfnREQ                        ; the device has the byte
        BNE.S     SendCMD_SCSISTUFF.SendCmdRts
        MOVE.B    D7,sICR+1(A3)                 ; ACK off
        DBF       D2,SendCMD_SCSISTUFF.NextCmdByte
        MOVEQ     #0,D0
SendCMD_SCSISTUFF.SendCmdRts:
        RTS

;---------------------------------------------------------------------------------------------------
; DataXfer                                                                                  $006EE2
;
; Moves the data of one TIB instruction, with the DMA mode of the chip. The processor moves each
; byte. The device sets REQ, and the chip answers with ACK.
;
; In a polled transfer, the code looks at the DMA request bit before each byte. It uses the
; addresses at SCSIDMA. In a blind transfer, it looks only before the first byte. It uses SCSIHsk,
; which has the same value as SCSIDMA in this machine ($F90200). There the hardware holds the
; processor until the chip has the next byte. If the byte does not come, the hardware gives a bus
; error. Thus the routine puts SCSIBusErr in the vector during the transfer.
;
; The end of a write is correct here. In the SE and the Mac II, the last test has the opposite
; condition. There is an error: before a blind compare, the code does not put the high word of the
; count into D5.
;
; The register A4 becomes the address of the Bus and Status register. The caller does not use the
; global variables after this.
;
; In:    D2.L  number of bytes
;        A2.L  address in memory
;        D3.L  6 = bDMAR
;        D4.W  low byte $FF = write, 0 = read, 1 = compare. Bit 15 = blind
;        D7.L  0
;        A3.L  SCSI chip
;        A6.L  the frame of SCSIMgr
; Out:   D0.W  0, or scPhaseErr, scCompareErr, scBusTOErr. Z flag agrees
;        D2.L  number of bytes, as before
; Uses:  D0, D1, D5, A0, A2, A4
; Name:  Apple, PatchIIROM.a:1242. PatchSEROM.a:1342 has ROMDataXfer with its address in the SE
; Apple: Patches/PatchIIROM.a:1242-1411 (for the Mac II)
; Doc:   Inside Macintosh: Devices, Using the SCSI Manager (polled and blind transfers)
;---------------------------------------------------------------------------------------------------
DataXfer:
        MOVEQ     #0,D0
        LEA       sBSR(A3),A4
        TST.L     D2
        BEQ.W     DataXfer.Xfer_rts             ; no bytes: no error
        MOVEM.L   D2/A1,-(SP)
        MOVE.W    #2,-scBusErrCount(A6)         ; SCSIBusErr counts it down
        MOVE.L    BusErrVct,-scBusErrSave(A6)
        LEA       SCSIBusErr(PC),A0
        MOVE.L    A0,BusErrVct
        TST.B     D4
        BPL.S     DataXfer.RdCmp                ; read or compare
        ; Write: wait for REQ, then start the DMA mode. This loop and the next ones have no time
        ;        limit: a device that stops here stops the Macintosh.
DataXfer.wreq:
        BTST      #bREQ,sCSR(A3)
        BEQ.S     DataXfer.wreq
        MOVE.B    D7,sTCR+1(A3)                 ; the phase Data Out: the device receives
        MOVE.B    #iDMA,sMR+1(A3)
        MOVE.B    #iDB,sICR+1(A3)               ; the chip sends its data register
        MOVE.B    D7,sDMAtx+1(A3)               ; any write here starts the DMA write
        BRA.S     DataXfer.ckphase
        ; Read: the DMA mode is on. Wait for a byte, or for a REQ. After a REQ, test the phase.
DataXfer.RdCmp:
        BTST      D3,(A4)
        BNE.S     DataXfer.BlChk                ; the first byte is there
        ; The code comes here only if the first look finds no byte in the chip. If the device is
        ; faster, this test does not run.
        BTST      #bREQ,sCSR(A3)
        BEQ.S     DataXfer.RdCmp
DataXfer.ckphase:
        BTST      #bPM,(A4)
        BNE.S     DataXfer.BlChk                ; the correct phase
        MOVEQ     #scPhaseErr,D0
        BRA.W     DataXfer.Xfer_Done
DataXfer.BlChk:
        TST.W     D4                            ; bit 15 = 1: a blind transfer
        BMI.S     DataXfer.BlkStart             ; blind
        ; D2 and D5 = low and high word of the number of bytes minus 1, for 2 DBF instructions.
        ; Select one of 3 loops.
        SUBQ.L    #1,D2
        MOVE.L    D2,D5
        SWAP      D5
        MOVEA.L   SCSIDMA,A1
        TST.B     D4                            ; the flags are for the 2 branches
        BMI.S     DataXfer.toWrite              ; write
        LEA       sIDR(A1),A0                   ; LEA keeps the flags
        BEQ.S     DataXfer.SnRd                 ; 0 = read
        ; Polled compare. It reads all bytes, also after a difference.
DataXfer.SnCmp:
        BTST      D3,(A4)
        BEQ.S     DataXfer.SnCmpChk             ; no byte
        MOVE.B    (A0),D1
        CMP.B     (A2)+,D1
        BEQ.S     DataXfer.SnCmp1
        MOVEQ     #scCompareErr,D0
DataXfer.SnCmp1:
        DBF       D2,DataXfer.SnCmp
        DBF       D5,DataXfer.SnCmp
        BRA.S     DataXfer.RdDone
DataXfer.SnCmpChk:
        BTST      #bPM,(A4)
        BNE.S     DataXfer.SnCmp                ; the phase is correct: wait
        BRA.S     DataXfer.RdPhaseErr
        ; Polled read.
DataXfer.SnRd:
        BTST      D3,(A4)
        BEQ.S     DataXfer.SnRdChk
        MOVE.B    (A0),(A2)+
        DBF       D2,DataXfer.SnRd
        DBF       D5,DataXfer.SnRd
        BRA.S     DataXfer.RdDone
DataXfer.SnRdChk:
        BTST      #bPM,(A4)
        BNE.S     DataXfer.SnRd                 ; the phase is correct: wait
DataXfer.RdPhaseErr:
        MOVEQ     #scPhaseErr,D0                ; the device has no more data
        BRA.S     DataXfer.RdDone
DataXfer.toWrite:
        ADDQ.L    #1,A1                         ; an odd address: the chip gets the writes there
        ; Polled write.
DataXfer.SnWr:
        BTST      D3,(A4)
        BEQ.S     DataXfer.SnWrChk
        MOVE.B    (A2)+,(A1)
        DBF       D2,DataXfer.SnWr
        DBF       D5,DataXfer.SnWr
        BRA.S     DataXfer.WrDone
DataXfer.SnWrChk:
        BTST      #bPM,(A4)
        BNE.S     DataXfer.SnWr                 ; the phase is correct: wait
        MOVEQ     #scPhaseErr,D0
        BRA.S     DataXfer.DMAOff
        ; Blind transfers. The code waits for the first byte, but not for the bytes after it.
DataXfer.BlkStart:
        MOVEA.L   SCSIHsk,A1
        LEA       sIDR(A1),A0
        ADDQ.L    #1,A1                         ; the same for the blind writes
DataXfer.DRQSync:
        BTST      D3,(A4)
        BEQ.S     DataXfer.DRQSync
        TST.B     D4
        BEQ.S     DataXfer.StartBlRd            ; 0 = read
        BMI.S     DataXfer.StartBlWr            ; $FF = write
        BSR.W     BlCmp1
        BRA.S     DataXfer.RdDone
DataXfer.StartBlRd:
        BSR.W     BlRd1
        BRA.S     DataXfer.RdDone
DataXfer.StartBlWr:
        BSR.W     BlWr1
        ; The end of a write operation. The last byte is in the chip, but possibly the device does
        ; not have it. The code waits until the chip wants one more byte, or until the phase
        ; changes.
        ; Each write instruction of the TIB then ends the DMA mode, and the next one starts it
        ; again. Thus an interrupt can make the time between 2 blocks long. This shows an error in
        ; Quantum disks of version 7.9: after 482 microseconds, the last byte of the block is not
        ; correct. A patch of Apple keeps the DMA mode on for the full TIB
        ; (PatchPortableROM.a:2863-3161).
DataXfer.WrDone:
        BTST      D3,(A4)
        BNE.S     DataXfer.DMAOff               ; the device has the byte
        BTST      #bPM,(A4)
        BNE.S     DataXfer.WrDone               ; the phase is correct: wait
DataXfer.DMAOff:
        MOVE.B    D7,sMR+1(A3)                  ; DMA mode off
        MOVE.B    D7,sICR+1(A3)                 ; release the data signals
        BRA.S     DataXfer.Xfer_Done
        ; The end of a read or compare. Wait until REQ is off, or until the device changes the
        ; phase.
DataXfer.RdDone:
        BTST      #bREQ,sCSR(A3)
        BEQ.S     DataXfer.Xfer_Done
        BTST      #bPM,(A4)
        BNE.S     DataXfer.RdDone
DataXfer.Xfer_Done:
        MOVE.L    -scBusErrSave(A6),BusErrVct
        MOVEM.L   (SP)+,D2/A1
        TST.W     D0
DataXfer.Xfer_rts:
        RTS

;---------------------------------------------------------------------------------------------------
; SCSIBusErr                                                                                $007000
;
; The bus error routine during a data transfer. A bus error here tells that the device did not send
; or get a byte in time. The first error of a transfer waits and tries again. The second one removes
; the exception frame, makes a frame of 3 words, and goes with RTE to FinishErr. That routine
; returns to DataXfer in place of the transfer loop.
;
; The first part is incorrect on a 68000. This processor puts 14 bytes on the stack for a bus error,
; but its RTE removes only 6. Thus SR gets the function code word and PC gets the address of the
; chip. Only the second part knows the size of the frame. There is also no test of the address.
;
; In:    (SP)  the exception frame of the bus error, 14 bytes. SR is at 8, and PC is at 10
;        A4.L  the Bus and Status register of the chip
;        A6.L  the frame of SCSIMgr, with the counter scBusErrCount
; Out:   none. After the second error, the code continues at FinishErr
; Uses:  D0, only at the second error
; Name:  ours. The BusErrHandler of Apple (PatchIIROM.a:1424) has other code
;---------------------------------------------------------------------------------------------------
SCSIBusErr:
        SUBQ.W    #1,-scBusErrCount(A6)
        BEQ.S     SCSIBusErr.Cleanup            ; the second error of this transfer
        MOVE.L    D0,-(SP)
        MOVE.W    #150,D0
SCSIBusErr.ErrWait:
        DBF       D0,SCSIBusErr.ErrWait         ; a short time for the device
        MOVE.L    (SP)+,D0
        RTE                                     ; incorrect on a 68000: the frame has 14 bytes, not 6
SCSIBusErr.Cleanup:
        MOVE.W    8(SP),D0                      ; SR at the time of the error
        ADDA.W    #14,SP                        ; remove the frame
        PEA       FinishErr(PC)                 ; the new PC
        MOVE.W    D0,-(SP)
        RTE

;---------------------------------------------------------------------------------------------------
; FinishErr                                                                                 $007024
;
; Gives the result after a bus error. The stack is as in the transfer loop that had the error
; (BlCmp1, BlRd1 or BlWr1). Thus the RTS goes back to DataXfer.
;
; In:    A4.L  the Bus and Status register of the chip
; Out:   D0.L  scBusTOErr, or scPhaseErr if the device is in a different phase
; Uses:  D0
; Name:  Apple, SCSIMgrHW.a:250
;---------------------------------------------------------------------------------------------------
FinishErr:
        MOVEQ     #scBusTOErr,D0
        BTST      #bPM,(A4)
        BNE.S     FinishErr.ErrorDone           ; the phase is correct: the device is too slow
        MOVEQ     #scPhaseErr,D0                ; the device changed the phase
FinishErr.ErrorDone:
        RTS
BlCmp:
        ; The loop of BlCmp1. BlCmp1 below starts it at its count instruction.
        MOVE.B    (A0),D1                       ; the next byte from the chip
        CMP.B     (A2)+,D1
        BEQ.S     BlCmp1
        MOVEQ     #scCompareErr,D0

;---------------------------------------------------------------------------------------------------
; BlCmp1                                                                                    $007038
;
; Compares bytes from the device with bytes in memory, blind. It reads all bytes, also after a
; difference. If D5.W is not the high word of the number, the loop reads an incorrect number.
;
; In:    A0.L  read address for DMA data
;        A2.L  address in memory
;        D2.W, D5.W  low and high word of the number of bytes. DataXfer does not set D5
;        D0.L  0
; Out:   D0.L  0, or scCompareErr
; Uses:  D0-D2, D5, A2
; Name:  Apple, PatchIIROM.a:1088 (ROMBlCmp1), with the address of this routine in the Mac II
;---------------------------------------------------------------------------------------------------
BlCmp1:
        DBF       D2,BlCmp
        DBF       D5,BlCmp
        RTS

;---------------------------------------------------------------------------------------------------
; BlRd1                                                                                     $007042
;
; Reads bytes from the device to memory, blind, in blocks of 64 bytes.
;
; MOVEP.L reads 4 bytes from 4 addresses, each 2 bytes after the one before. The chip ignores the
; low address bits, thus all 4 come from the same data register. One instruction gets 4 bytes in the
; correct sequence. The loop has 16 of these, and no tests between them.
;
; In:    A0.L  read address for DMA data
;        A2.L  address in memory
;        D2.L  number of bytes, not 0
;        D3.L  6: a shift by 6 bits divides by 64
;        D7.L  0: bit number 0
; Out:   D0.L  0
; Uses:  D0-D2, D5, A2
; Name:  Apple, PatchIIROM.a:1089 (ROMBlRd1), with the address of this routine in the Mac II
;---------------------------------------------------------------------------------------------------
BlRd1:
        ; MOVE.L must have an even address. If A2 is odd, move one byte first.
        MOVE.L    A2,D5
        BTST      D7,D5                         ; D7 = 0: is bit 0 set?
        BEQ.S     BlRd1.even
        MOVE.B    (A0),(A2)+
        SUBQ.L    #1,D2
BlRd1.even:
        MOVE.L    D2,D1                         ; D1 = number of 64-byte blocks
        LSR.L     D3,D1
        BEQ.S     BlRd1.rest                    ; less than 64 bytes
        SUBQ.L    #1,D1
        MOVEQ     #64-1,D5
        AND.L     D5,D2                         ; D2 = number of bytes after the blocks
        MOVE.L    D1,D0                         ; the high word of the number of blocks, for a second DBF
        SWAP      D0
BlRd1.block:
        MOVEP.L   0(A0),D5
        MOVE.L    D5,(A2)+
        MOVEP.L   0(A0),D5
        MOVE.L    D5,(A2)+
        MOVEP.L   0(A0),D5
        MOVE.L    D5,(A2)+
        MOVEP.L   0(A0),D5
        MOVE.L    D5,(A2)+
        MOVEP.L   0(A0),D5
        MOVE.L    D5,(A2)+
        MOVEP.L   0(A0),D5
        MOVE.L    D5,(A2)+
        MOVEP.L   0(A0),D5
        MOVE.L    D5,(A2)+
        MOVEP.L   0(A0),D5
        MOVE.L    D5,(A2)+
        MOVEP.L   0(A0),D5
        MOVE.L    D5,(A2)+
        MOVEP.L   0(A0),D5
        MOVE.L    D5,(A2)+
        MOVEP.L   0(A0),D5
        MOVE.L    D5,(A2)+
        MOVEP.L   0(A0),D5
        MOVE.L    D5,(A2)+
        MOVEP.L   0(A0),D5
        MOVE.L    D5,(A2)+
        MOVEP.L   0(A0),D5
        MOVE.L    D5,(A2)+
        MOVEP.L   0(A0),D5
        MOVE.L    D5,(A2)+
        MOVEP.L   0(A0),D5
        MOVE.L    D5,(A2)+
        DBF       D1,BlRd1.block
        DBF       D0,BlRd1.block
        BRA.S     BlRd1.rest
BlRd1.byte:
        MOVE.B    (A0),(A2)+
BlRd1.rest:
        DBF       D2,BlRd1.byte                 ; the bytes after the blocks
        MOVEQ     #0,D0                         ; no error
        RTS

;---------------------------------------------------------------------------------------------------
; BlWr1                                                                                     $0070D0
;
; Writes bytes from memory to the device, blind, in blocks of 64 bytes. It is the same as
; BlRd1 in the other direction.
;
; In:    A1.L  write address for DMA data
;        A2.L  address in memory
;        D2.L  number of bytes, not 0
;        D3.L  6: a shift by 6 bits divides by 64
;        D7.L  0: bit number 0
; Out:   D0.L  0
; Uses:  D0-D2, D5, A2
; Name:  Apple, PatchIIROM.a:1090 (ROMBlWr1), with the address of this routine in the Mac II
;---------------------------------------------------------------------------------------------------
BlWr1:
        MOVE.L    A2,D5
        BTST      D7,D5                         ; an odd address?
        BEQ.S     BlWr1.even
        MOVE.B    (A2)+,(A1)                    ; yes: one byte first
        SUBQ.L    #1,D2
BlWr1.even:
        MOVE.L    D2,D1                         ; D1 = number of 64-byte blocks
        LSR.L     D3,D1
        BEQ.S     BlWr1.rest                    ; less than 64 bytes
        SUBQ.L    #1,D1
        MOVEQ     #64-1,D5
        AND.L     D5,D2                         ; D2 = number of bytes after the blocks
        MOVE.L    D1,D0                         ; the high word of the number of blocks, for a second DBF
        SWAP      D0
BlWr1.block:
        MOVE.L    (A2)+,D5
        MOVEP.L   D5,0(A1)                      ; 4 bytes to the same register
        MOVE.L    (A2)+,D5
        MOVEP.L   D5,0(A1)
        MOVE.L    (A2)+,D5
        MOVEP.L   D5,0(A1)
        MOVE.L    (A2)+,D5
        MOVEP.L   D5,0(A1)
        MOVE.L    (A2)+,D5
        MOVEP.L   D5,0(A1)
        MOVE.L    (A2)+,D5
        MOVEP.L   D5,0(A1)
        MOVE.L    (A2)+,D5
        MOVEP.L   D5,0(A1)
        MOVE.L    (A2)+,D5
        MOVEP.L   D5,0(A1)
        MOVE.L    (A2)+,D5
        MOVEP.L   D5,0(A1)
        MOVE.L    (A2)+,D5
        MOVEP.L   D5,0(A1)
        MOVE.L    (A2)+,D5
        MOVEP.L   D5,0(A1)
        MOVE.L    (A2)+,D5
        MOVEP.L   D5,0(A1)
        MOVE.L    (A2)+,D5
        MOVEP.L   D5,0(A1)
        MOVE.L    (A2)+,D5
        MOVEP.L   D5,0(A1)
        MOVE.L    (A2)+,D5
        MOVEP.L   D5,0(A1)
        MOVE.L    (A2)+,D5
        MOVEP.L   D5,0(A1)
        DBF       D1,BlWr1.block
        DBF       D0,BlWr1.block
        BRA.S     BlWr1.rest
BlWr1.byte:
        MOVE.B    (A2)+,(A1)
BlWr1.rest:
        DBF       D2,BlWr1.byte                 ; the bytes after the blocks
        MOVEQ     #0,D0                         ; no error
        RTS

;---------------------------------------------------------------------------------------------------
; GetStat                                                                                   $00715E
;
; Gets the status byte from the device.
;
; In:    A3.L  SCSI chip
; Out:   D2.B  status. The other bits of D2 do not change
;        D0.L  0, scCommErr or scPhaseErr. Z flag agrees
; Uses:  D0-D2, D5
; Name:  Apple, SCSIMgrOld.a:854
; Apple: OS/SCSIMgr/SCSIMgrOld.a:854-869
;---------------------------------------------------------------------------------------------------
GetStat:
        MOVE.B    #iCD+iIO,sTCR+1(A3)           ; the status phase
        BSR.W     wfREQ
        BNE.S     GetStat.exit
        BSR.W     CheckPhase
        BNE.S     GetStat.exit
        MOVE.B    sCDR(A3),D2                   ; the byte
        MOVE.B    #iACK,sICR+1(A3)
        BSR.W     wfnREQ                        ; the device sees the ACK
        BNE.S     GetStat.exit
        MOVE.B    D7,sICR+1(A3)
        MOVEQ     #0,D0
GetStat.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; GetMsg                                                                                    $007186
;
; Gets a message byte from the device.
;
; In:    A3.L  SCSI chip
; Out:   D2.L  message
;        D0.L  0, scCommErr or scPhaseErr. Z flag agrees
; Uses:  D0-D2, D5
; Name:  Apple, SCSIMgrOld.a:876
; Apple: OS/SCSIMgr/SCSIMgrOld.a:876-898
;---------------------------------------------------------------------------------------------------
GetMsg:
        MOVE.B    #iMSG+iCD+iIO,sTCR+1(A3)      ; the message phase, from the device
        BSR.W     wfREQ
        BNE.S     GetMsg.exit
        BSR.W     CheckPhase
        BNE.S     GetMsg.exit
        MOVEQ     #0,D2
        MOVE.B    sCDR(A3),D2                   ; the byte
        MOVE.B    sICR(A3),D0
        BSET      #4,D0                         ; iACK on
        MOVE.B    D0,sICR+1(A3)
        BSR.W     wfnREQ
        BNE.S     GetMsg.exit
        MOVE.B    sICR(A3),D0
        BCLR      #4,D0                         ; iACK off
        MOVE.B    D0,sICR+1(A3)
        MOVEQ     #0,D0
GetMsg.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; SendMsg                                                                                   $0071BE
;
; Sends a message byte to the device.
;
; In:    D2.B  message
;        A3.L  SCSI chip
; Out:   D0.L  0, scCommErr or scPhaseErr. Z flag agrees
; Uses:  D0, D1, D5
; Name:  Apple, SCSIMgrOld.a:904
; Apple: OS/SCSIMgr/SCSIMgrOld.a:904-921
;---------------------------------------------------------------------------------------------------
SendMsg:
        MOVE.B    #iMSG+iCD,sTCR+1(A3)          ; the message phase, to the device
        BSR.W     wfREQ
        BNE.S     SendMsg.exit
        BSR.W     CheckPhase
        BNE.S     SendMsg.exit
        MOVE.B    #iDB,sICR+1(A3)               ; this also sets ATN off
        MOVE.B    D2,sODR+1(A3)
        MOVE.B    #iACK+iDB,sICR+1(A3)
        BSR.S     wfnREQ
        BNE.S     SendMsg.exit
        MOVE.B    D7,sICR+1(A3)
        MOVEQ     #0,D0
SendMsg.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; busdelay                                                                                  $0071EC
;
; Waits 1/128 ms = 7.8 microseconds, until the signals of the bus are stable. TimeDBRA is the number
; of DBF instructions in 1 ms, which the startup code measured.
;
; In:    none
; Out:   none
; Uses:  D0
; Name:  Apple, SCSIMgrOld.a:931
; Apple: OS/SCSIMgr/SCSIMgrOld.a:925-936
;---------------------------------------------------------------------------------------------------
busdelay:
        MOVE.W    TimeDBRA,D0
        LSR.W     #7,D0
busdelay.wait:
        DBF       D0,busdelay.wait
        RTS

;---------------------------------------------------------------------------------------------------
; SCSIBusReset                                                                              $0071F8
;
; Resets the SCSI bus, and waits 500 ms until the devices are ready again.
;
; In:    D7.L  0
;        A3.L  SCSI chip
; Out:   none
; Uses:  D0, D5
; Name:  ours. ResetBus of Apple (SCSIMgrNew.a:244) has other code
;---------------------------------------------------------------------------------------------------
SCSIBusReset:
        MOVE.W    TimeDBRA,D0
        LSR.W     #2,D0                         ; the time for the signal: 250 microseconds
        MOVE.W    SR,-(SP)
        ORI.W     #$300,SR                      ; no interrupts while the reset signal is on
        MOVE.B    #iRST,sICR+1(A3)
SCSIBusReset.signal:
        DBF       D0,SCSIBusReset.signal
        MOVE.B    D7,sICR+1(A3)
        TST.B     sRESET(A3)                    ; a read operation here clears the interrupt that the reset makes
        MOVE.W    (SP)+,SR
        MOVE.W    TimeDBRA,D0
        MULU.W    #500,D0                       ; 500 ms
        MOVE.L    D0,D5
        SWAP      D5
SCSIBusReset.ready:
        DBF       D0,SCSIBusReset.ready
        DBF       D5,SCSIBusReset.ready
        MOVE.B    D7,sMR+1(A3)
        RTS

;---------------------------------------------------------------------------------------------------
; wfbsy                                                                                     $007232
;
; Waits until a device sets the BSY signal.
;
; In:    D1.W  time limit in ms
;        A3.L  SCSI chip
; Out:   D0.L  0, or scCommErr if the time is over. Z flag agrees
; Uses:  D0, D1, D5
; Name:  Apple, SCSIMgrOld.a:943
; Apple: OS/SCSIMgr/SCSIMgrOld.a:943-956
;---------------------------------------------------------------------------------------------------
wfbsy:
        MULU.W    TimeSCSIDBHc,D1               ; the number of loops
        MOVE.L    D1,D5
        SWAP      D5                            ; D5 = high word
        MOVEQ     #0,D0
wfbsy.wait:
        BTST      #bBSY,sCSR(A3)
        DBNE      D1,wfbsy.wait
        DBNE      D5,wfbsy.wait
        BNE.S     wfbsy.exit
        MOVEQ     #scCommErr,D0
wfbsy.exit:
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; wfnREQ                                                                                    $007252
;
; Waits until the device releases its REQ signal. This shows that it has the byte, or that it saw
; the ACK.
;
; In:    A3.L  SCSI chip
; Out:   D0.L  0, or scCommErr after 256 ms. Z flag agrees
; Uses:  D0, D1, D5
; Name:  Apple, SCSIMgrOld.a:964
; Apple: OS/SCSIMgr/SCSIMgrOld.a:964-979
;---------------------------------------------------------------------------------------------------
wfnREQ:
        MOVEQ     #0,D1
        MOVE.W    TimeSCSIDBHc,D1               ; the number of loops in 1 ms
        LSL.L     #8,D1                         ; 256 times the count for 1 ms
        MOVE.L    D1,D5
        SWAP      D5                            ; D5 = high word
        MOVEQ     #0,D0
wfnREQ.wait:
        BTST      #bREQ,sCSR(A3)
        DBEQ      D1,wfnREQ.wait
        DBEQ      D5,wfnREQ.wait
        BEQ.S     wfnREQ.exit
        MOVEQ     #scCommErr,D0
wfnREQ.exit:
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; wfREQ                                                                                     $007276
;
; Waits until the device sets its REQ signal. This shows that it wants to send or get a byte.
;
; In:    A3.L  SCSI chip
; Out:   D0.L  0, or scCommErr after 256 ms. Z flag agrees
; Uses:  D0, D1, D5
; Name:  Apple, SCSIMgrOld.a:987
; Apple: OS/SCSIMgr/SCSIMgrOld.a:987-1002
;---------------------------------------------------------------------------------------------------
wfREQ:
        MOVEQ     #0,D1
        MOVE.W    TimeSCSIDBHc,D1               ; the number of loops in 1 ms
        LSL.L     #8,D1                         ; 256 times the count for 1 ms
        MOVE.L    D1,D5
        SWAP      D5                            ; D5 = high word
        MOVEQ     #0,D0
wfREQ.wait:
        BTST      #bREQ,sCSR(A3)
        DBNE      D1,wfREQ.wait
        DBNE      D5,wfREQ.wait
        BNE.S     wfREQ.exit
        MOVEQ     #scCommErr,D0
wfREQ.exit:
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; CyclePhase                                                                                $00729A
;
; Brings a device into the phase that the program wants. While the device is in a different phase,
; the routine does what the device wants: it reads bytes and does not keep them, or it sends bytes
; with the value $EE. SCSIComplete uses this to come to the status phase after an incomplete
; transfer.
;
; In:    A3.L  SCSI chip, with the phase that the program wants in sTCR
;        D7.L  0
; Out:   D0.W  0 = the phase was already correct, scComplPhaseErr = the routine moved bytes,
;              scCommErr = no REQ. Z flag agrees
; Uses:  D0-D3, D5
; Name:  Apple, SCSIMgrOld.a:1010
; Apple: OS/SCSIMgr/SCSIMgrOld.a:1010-1050
;---------------------------------------------------------------------------------------------------
CyclePhase:
        MOVE.W    D7,-(SP)                      ; (SP) = result
CyclePhase.CyclePhase1:
        BSR.S     wfREQ
        BEQ.S     CyclePhase.request            ; the device wants to move a byte
        MOVE.W    D0,(SP)                       ; no REQ
        BRA.S     CyclePhase.CycleRts
CyclePhase.request:
        BTST      #bPM,sBSR(A3)
        BEQ.S     CyclePhase.MatchPhase
        BRA.S     CyclePhase.CycleRts           ; the correct phase
        ; Set the phase in the chip to that of the device. I/O, C/D and MSG are bits 2 to 4 of sCSR
        ; and, in the same sequence, bits 0 to 2 of sTCR.
CyclePhase.MatchPhase:
        MOVE.B    sTCR(A3),D3                   ; D3 = the phase that the program wants
        MOVE.B    sCSR(A3),D2
        ASR.L     #2,D2
        ANDI.B    #7,D2
        MOVE.B    D2,sTCR+1(A3)
        BTST      #bIO,sCSR(A3)
        BEQ.S     CyclePhase.WriteFiller        ; the device wants a byte
        MOVE.B    sCDR(A3),D2                   ; read a byte, and ignore it
        MOVE.B    #iACK,sICR+1(A3)
        BRA.S     CyclePhase.CycleHndshk
CyclePhase.WriteFiller:
        MOVE.B    #iDB,sICR+1(A3)
        MOVE.B    #$EE,sODR+1(A3)               ; a byte without a meaning
        MOVE.B    #iACK+iDB,sICR+1(A3)
CyclePhase.CycleHndshk:
        MOVE.W    #scComplPhaseErr,(SP)
        BSR.W     wfnREQ
        BNE.S     CyclePhase.CycleRts
        MOVE.B    D7,sICR+1(A3)
        MOVE.B    D3,sTCR+1(A3)                 ; the initial phase again
        BSR.W     busdelay
        BTST      #bPM,sBSR(A3)
        BEQ.S     CyclePhase.CyclePhase1        ; not yet: the next byte
CyclePhase.CycleRts:
        MOVE.W    (SP)+,D0
        RTS

;---------------------------------------------------------------------------------------------------
; CheckPhase                                                                                $007306
;
; Examines if the bus is in the phase that sTCR has.
;
; In:    A3.L  SCSI chip
; Out:   D0.L  0, or scPhaseErr. Z flag agrees
; Uses:  D0
; Name:  Apple, SCSIMgrOld.a:1058
; Apple: OS/SCSIMgr/SCSIMgrOld.a:1058-1066
;---------------------------------------------------------------------------------------------------
CheckPhase:
        MOVEQ     #0,D0
        BTST      #bPM,sBSR(A3)
        BNE.S     CheckPhase.exit
        MOVEQ     #scPhaseErr,D0
CheckPhase.exit:
        TST.W     D0
        RTS
