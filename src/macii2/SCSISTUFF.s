; SCSISTUFF.s
; SCSI Manager (OS/SCSIMgr/SCSIMgrOld.a)
; $026636-$026D98
;
; This introduction is about the 2 files SCSISTUFF.s and TIMEMGR.s.
;
; These 2 files are managers that have no relation. The SCSI Manager gives commands and data to the
; devices on the SCSI bus, through the 5380 chip. It knows no disks and no blocks. The drivers of
; the disks do that, and SCSIBoots.s loads them. The Time Manager starts at InsTime. It calls a
; routine after a time in milliseconds. The disk driver .Sony uses it for its waits.
;
; SCSI CALLS. All calls go through one trap, _SCSIDispatch, with a selector on the stack. SCSIMgr
; gets the address of the routine from a table in RAM, at the start of the block at SCSIGlobals. The
; block also has G_State, which is 1 while a program has the bus. One operation has these calls:
;
;     SCSIGet          reserve the manager with G_State, then get the bus from the other devices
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
; PHASES. After the selection, the device controls the sequence. It shows with 3 signals which type
; of byte comes next (the phase), and sets REQ for each byte. For a command, a status or a message,
; the code writes the phase that it wants into the chip, and waits for REQ. Then SCSICheckPhase
; compares the 2 phases. If they are different, the result is scPhaseErr. In SCSIComplete,
; SCSICyclePhase then moves bytes without a use, until the status phase comes or REQ does not
; change in 256 ms.
;
; DATA. The caller of SCSIRead or SCSIWrite gives a small program, the TIB. Each instruction has a
; word for the operation and 2 longs, usually the address and the number of bytes. There are 8
; operations, from scInc to scComp. SCSITransfer moves the data of one instruction.
;
; THE CHIP. It has 3 addresses. InitSCSIGlobals writes them into low memory.
; Two of them are different on a board before revision 8 (REV8CHK):
;
;     variable   revision 8   before it   function
;     SCSIBase   $50F10000    $50F10000   the registers
;     SCSIDMA    $50F12000    $50F14000   the data of a polled transfer
;     SCSIHsk    $50F06000    $50F08000   the data of a blind transfer, with a handshake
;
; A polled transfer examines the chip before each byte. A blind transfer waits only for the first
; byte. After that, the hardware stops the processor at each access until the chip is ready. The
; blind read and the blind write move blocks of 32 bytes with MOVE.L. The chip has 8 bits, thus the
; 68020 makes 4 accesses for each long.
;
; THE BUS ERROR. If a byte does not come in time in a blind transfer, the hardware gives a bus
; error. SCSITransfer puts SCSIBusErr into the vector before it moves data, and puts the old address
; back at the end. The exception frame of the 68020 has more than one size. SCSIBusErr removes 46
; words, the size of the long one, and makes a frame of 4 words. The RTE then goes to SCSIBusErrEnd
; and not to the instruction with the error. The result is scBusTOErr, or scPhaseErr if the device
; changed the phase.
;
; TIME MANAGER. The block at TimeVars has the queue of the tasks (MSQueue), the active task
; (TTAppoint) and the time in the timer (TTInt). The field tmCount of a task is the time in ms
; until its end. The value 0 tells that the task does not wait.
;
; All tasks use one timer, timer 2 of VIA1, with an interrupt of level 1. TimeSelectTask finds the
; task with the shortest time, and TimeStartTimer starts the timer for it. The timer has 16 bits and
; counts 783 cycles for 1 ms, thus one start is for a maximum of 83 ms. At its end, TimeTimer2Int
; subtracts TTInt from each task that waits. It starts the timer again if a task still waits, and
; then calls the routines of the tasks that are at their end. To operate again, a task needs a new
; call of PrimeTime.
;
; If the time of a new task is shorter than that of the active task, the timer must start again.
; PrimeTime puts the time since the last start into TTInt, and adds it to the new task. Then it
; calls TimeTimer2Int, as if the timer were at its end. PrimeTime does this with the interrupts off.
; If the timer comes to its end in this time, it continues from $FFFF. PrimeTime then ignores its
; value and uses 0 as the time until the end. The timer can also end after the test for this. This
; is a fault of PrimeTime.
;
; FAULTS. DoSCSIGet, DoSCSIRead, DoSCSIComplete, SCSIWaitResel, SCSITransfer and SCSIBusErr have
; faults.

;---------------------------------------------------------------------------------------------------
; InitSCSIMgr                                                                               $026636
;
; Starts the SCSI Manager. It makes the block of global variables in the system heap, with a table
; of 24 addresses, one for each selector. Then it gets 2 SCSI IDs from the parameter RAM: that of
; this Macintosh, and that of the internal disk. At the end it resets the SCSI bus, if a bit of the
; parameter RAM does not forbid it.
;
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
        BNE.S     InitSCSIMgr.exit              ; no memory: there is no SCSI Manager
        MOVE.L    A0,SCSIGlobals
        ; Make the table of addresses, the first 96 bytes of the block.
        MOVEQ     #24-1,D1
        LEA       SCSIOffsets(PC),A1
        MOVE.L    A1,D0                         ; the offsets are from the start of the table in the ROM
InitSCSIMgr.addr:
        MOVEQ     #0,D2
        MOVE.W    (A1)+,D2
        ADD.L     D0,D2
        MOVE.L    D2,(A0)+
        DBF       D1,InitSCSIMgr.addr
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
        BEQ.S     InitSCSIMgr.haveID            ; correct
        MOVE.W    #$100*($48+scDefaultID)+$48,(SP) ; ID 7, ID 0, and the test bits
        MOVEA.L   SP,A0
        MOVE.L    #scgIDsPRAM,D0
        _WriteXPRam
InitSCSIMgr.haveID:
        MOVE.W    (SP),D0
        ANDI.W    #$707,D0                      ; the 2 IDs
        MOVE.B    D0,SCSIPoll                   ; LoadDrivers.s, WaitForInternal.s and MISCMGR.s read this ID
        LSR.W     #8,D0                         ; the ID of this Macintosh
        MOVEQ     #1,D1
        LSL.B     D0,D1                         ; D1 = the bit for this ID
        MOVEA.L   SCSIGlobals,A0
        MOVE.B    D1,G_ID(A0)
        MOVE.B    D1,SCSIDrvrs
        BTST      #$F,(SP)                      ; bit 7 of byte 2: on memory, BTST uses the bit number modulo 8
        BNE.S     InitSCSIMgr.noReset           ; 1 = no reset at the start
        ; SCSIReset. The 2 bytes of the parameter RAM stay on the stack. They are the space for the
        ; result.
        CLR.W     -(SP)                         ; scsiReset
        _SCSIDispatch
InitSCSIMgr.noReset:
        ADDQ.L    #2,SP                         ; remove the result
InitSCSIMgr.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; SCSIMgr                                                                                   $0266A4
;
; The trap _SCSIDispatch: the SCSI Manager. A word on the stack selects the routine. Programs call
; SCSIGet, SCSISelect, SCSICmd, then SCSIRead or SCSIWrite, and at the end SCSIComplete.
;
; The code from here to SCSIExit has all the routines that a program can call. SCSIMgr saves the
; registers and makes a frame, and each routine starts with these registers. Each one puts its
; result, if it has one, in the frame and goes to SCSIExit with the number of argument bytes in D0.
;
; In:    4(SP).W  selector, 0 to 23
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
        CMPI.W    #24,D0
        BCC.S     SCSIBadCall                   ; selector too large: system error
        LINK.W    A6,#-scBusErrSave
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
SCSIOffsets:
        DC.W      DoSCSIReset-SCSIOffsets       ; 0   SCSIReset
        DC.W      DoSCSIGet-SCSIOffsets         ; 1   SCSIGet
        DC.W      DoSCSISelect-SCSIOffsets      ; 2   SCSISelect
        DC.W      DoSCSICmd-SCSIOffsets         ; 3   SCSICmd
        DC.W      DoSCSIComplete-SCSIOffsets    ; 4   SCSIComplete
        DC.W      DoSCSIRead-SCSIOffsets        ; 5   SCSIRead
        DC.W      DoSCSIWrite-SCSIOffsets       ; 6   SCSIWrite
        DC.W      DoSCSIInstall-SCSIOffsets     ; 7   SCSIInstall: no operation
        DC.W      DoSCSIRBlind-SCSIOffsets      ; 8   SCSIRBlind
        DC.W      DoSCSIWBlind-SCSIOffsets      ; 9   SCSIWBlind
        DC.W      DoSCSIStat-SCSIOffsets        ; 10  SCSIStat
        DC.W      DoSCSISelect-SCSIOffsets      ; 11  SCSISelAtn
        DC.W      DoSCSIMsgIn-SCSIOffsets       ; 12  SCSIMsgIn
        DC.W      DoSCSIMsgOut-SCSIOffsets      ; 13  SCSIMsgOut
        DC.W      DoSCSIReselect-SCSIOffsets    ; 14  SCSIReselect
        DC.W      DoSCSIReselect-SCSIOffsets    ; 15  SCSIReselAtn
        DC.W      DoSCSIDisconnect-SCSIOffsets  ; 16  SCSIDisconnect
        DC.W      SCSIBadCall-SCSIOffsets       ; 17 to 23: no routine
        DC.W      SCSIBadCall-SCSIOffsets
        DC.W      SCSIBadCall-SCSIOffsets
        DC.W      SCSIBadCall-SCSIOffsets
        DC.W      SCSIBadCall-SCSIOffsets
        DC.W      SCSIBadCall-SCSIOffsets
        DC.W      SCSIBadCall-SCSIOffsets

;---------------------------------------------------------------------------------------------------
; SCSIBadCall                                                                               $0266FE
;
; A selector that has no routine: system error 12. The routine does not return.
;
; In:    none
; Out:   does not return
; Uses:  D0
; Name:  ours (Apple: ROMUnimp, PatchIIROM.a:1086. Later Unimplemented, SCSIMgrOld.a:234)
;---------------------------------------------------------------------------------------------------
SCSIBadCall:
        MOVEQ     #dsCoreErr,D0
        _SysError
SCSIBadCall.forever:
        BRA.S     SCSIBadCall.forever           ; it is not safe to continue

;---------------------------------------------------------------------------------------------------
; DoSCSIInstall                                                                             $026704
;
; SCSIInstall: it has no work, and its result space does not change.
;
; In:    none
; Out:   none
; Uses:  D0, D2-D7, A0, A2-A4, A6.
;        D2-D7, A2-A4 and A6 get the values that SCSIMgr saved
; Name:  Apple, PatchPlusROM.a:4162
;---------------------------------------------------------------------------------------------------
DoSCSIInstall:
        BRA.S     SCSINoArgs

;---------------------------------------------------------------------------------------------------
; DoSCSIStat                                                                                $026706
;
; FUNCTION SCSIStat: INTEGER. Gives 2 registers of the chip: the high byte is Bus and Status, the low
; byte is Current SCSI Bus Status.
;
; In:    A3.L  SCSI chip
; Out:   ssaResult(A6).W  the 2 registers
; Uses:  D0, D2-D7, A0, A2-A4, A6.
;        D2-D7, A2-A4 and A6 get the values that SCSIMgr saved
; Name:  Apple, SCSIMgrOld.a:261
;---------------------------------------------------------------------------------------------------
DoSCSIStat:
        MOVE.B    sBSR(A3),ssaResult(A6)
        MOVE.B    sCSR(A3),ssaResult+1(A6)
        BRA.S     SCSINoArgs

;---------------------------------------------------------------------------------------------------
; DoSCSIReset                                                                               $026714
;
; FUNCTION SCSIReset: OSErr. Resets the bus and all devices on it. The bus is then free for the next
; program. SCSINoArgs is the end of SCSIReset, SCSIGet, SCSIStat and SCSIInstall.
;
; In:    D7.L  0
;        A3.L  SCSI chip
;        A4.L  global variables
; Out:   srsetResult(A6).W  0
; Uses:  D0, D2-D7, A0, A2-A4, A6.
;        D2-D7, A2-A4 and A6 get the values that SCSIMgr saved
; Name:  Apple, SCSIMgrOld.a:283
;---------------------------------------------------------------------------------------------------
DoSCSIReset:
        BSR.W     SCSIBusReset
        MOVE.W    D7,srsetResult(A6)            ; the result is always 0
        MOVE.B    D7,G_State(A4)
        MOVE.W    D7,scgWord62(A4)
SCSINoArgs:
        MOVEQ     #0,D0                         ; no argument bytes
        BRA.W     SCSIExit

;---------------------------------------------------------------------------------------------------
; DoSCSIGet                                                                                 $02672A
;
; FUNCTION SCSIGet: OSErr. Gets the bus for the caller. If G_State is not 0, the result is
; scMgrBusyErr immediately.
;
; There is an error: the test and the change of G_State are 2 instructions. If an interrupt routine
; calls SCSIGet between them, the 2 callers find the bus free. The second one starts its operation.
; If it keeps the bus, the first one then gets scArbNBErr and clears G_State, although the bus is in
; use. The patch PMAB466 has one BSET for the test and the change (PatchIIROM.a:1107-1120).
;
; In:    A4.L  global variables
; Out:   sgtResult(A6).W  0, scMgrBusyErr, or scArbNBErr
; Uses:  D0-D7, A0, A2-A4, A6. D2-D7, A2-A4 and A6 get the values that SCSIMgr saved
; Name:  ours (Apple: DoSCSIGet, SCSIMgrOld.a:315)
;---------------------------------------------------------------------------------------------------
DoSCSIGet:
        TST.B     G_State(A4)
        BEQ.S     DoSCSIGet.free                ; no operation has the bus
        MOVEQ     #scMgrBusyErr,D0
        BRA.S     DoSCSIGet.getDone
DoSCSIGet.free:
        MOVE.B    #1,G_State(A4)                ; reserve it
        BSR.W     SCSIArbitrate
        BEQ.S     DoSCSIGet.getDone             ; no error
        MOVE.B    D7,G_State(A4)                ; the chip did not get the bus: release it
DoSCSIGet.getDone:
        MOVE.W    D0,sgtResult(A6)
        BRA.S     SCSINoArgs

;---------------------------------------------------------------------------------------------------
; DoSCSISelect                                                                              $02674A
;
; FUNCTION SCSISelect (targetID: INTEGER): OSErr, and SCSISelAtn. Selects a device. SCSISelAtn also
; sets the ATN signal, which tells the device that a message comes.
;
; In:    D1.W  selector
;        sslTarget(A6).W  SCSI ID of the device
; Out:   sslResult(A6).W  0, or scCommErr. After an error the bus is free for the next SCSIGet
; Uses:  D0-D7, A0, A2-A4, A6.
;        D2-D7, A2-A4 and A6 get the values that SCSIMgr saved
; Name:  Apple, SCSIMgrOld.a:371
;---------------------------------------------------------------------------------------------------
DoSCSISelect:
        MOVEQ     #0,D0
        CMPI.W    #scsiSelAtn,D1
        BNE.S     DoSCSISelect.noAtn
        BSET      #$1F,D0                       ; bit 31 = with ATN
DoSCSISelect.noAtn:
        MOVE.W    sslTarget(A6),D0              ; the ID
        MOVE.W    #250,D6                       ; time limit in ms
        BSR.W     SCSISelectDev
        BEQ.S     DoSCSISelect.selDone
        MOVE.B    D7,G_State(A4)                ; no device: release the bus
DoSCSISelect.selDone:
        MOVE.W    D0,sslResult(A6)
        MOVEQ     #2,D0                         ; 2 argument bytes
        BRA.W     SCSIExit

;---------------------------------------------------------------------------------------------------
; DoSCSICmd                                                                                 $026772
;
; FUNCTION SCSICmd (buffer: Ptr; count: INTEGER): OSErr. Sends a command block to the device.
;
; In:    scdBuffer(A6).L  address of the bytes
;        scdCount(A6).W  number of bytes, not 0
; Out:   scdResult(A6).W  0, scCommErr or scPhaseErr. After an error G_State is 0, but the device
;                         can have the bus
; Uses:  D0-D7, A0, A2-A4, A6.
;        D2-D7, A2-A4 and A6 get the values that SCSIMgr saved
; Name:  Apple, SCSIMgrOld.a:399
;---------------------------------------------------------------------------------------------------
DoSCSICmd:
        MOVEA.L   scdBuffer(A6),A2
        MOVE.W    scdCount(A6),D2               ; number of bytes
        BSR.W     SCSISendCmd
        BEQ.S     DoSCSICmd.cmdDone
        MOVE.B    D7,G_State(A4)                ; error: release the bus
DoSCSICmd.cmdDone:
        MOVE.W    D0,scdResult(A6)
        MOVEQ     #6,D0                         ; 6 argument bytes
        BRA.W     SCSIExit

;---------------------------------------------------------------------------------------------------
; DoSCSIWBlind                                                                              $02678E
;
; The start of SCSIWBlind. Bit 15 of D4 tells SCSITransfer not to look before each byte (Apple:
; blind). DoSCSIWrite follows and sets the direction.
;
; In:    D4.L  0
;        srwTIB(A6).L  address of the first instruction of the TIB
; Out:   srwResult(A6).W  the result
; Uses:  D0-D7, A0-A4, A6. D2-D7, A2-A4 and A6 get the values that SCSIMgr saved
; Name:  ours (Apple: NewSCSIWBlind, SCSIMgrOld.a:481)
;---------------------------------------------------------------------------------------------------
DoSCSIWBlind:
        BSET      #$F,D4

;---------------------------------------------------------------------------------------------------
; DoSCSIWrite                                                                               $026792
;
; The start of SCSIWrite. The low byte of D4 becomes $FF = write. SCSITransfer starts the DMA mode
; of the chip for each write instruction of the TIB.
;
; In:    D4.W  $8000 for SCSIWBlind, or 0
;        srwTIB(A6).L  address of the first instruction of the TIB
; Out:   srwResult(A6).W  the result
; Uses:  D0-D7, A0-A4, A6. D2-D7, A2-A4 and A6 get the values that SCSIMgr saved
; Name:  ours (Apple: NewSCSIWrite, SCSIMgrOld.a:494)
;---------------------------------------------------------------------------------------------------
DoSCSIWrite:
        ST        D4
        BRA.S     SCSIRunTIB

;---------------------------------------------------------------------------------------------------
; DoSCSIRBlind                                                                              $026796
;
; The start of SCSIRBlind: a read operation without a look before each byte. SCSIRunTIB follows.
;
; In:    D4.L  0
;        srwTIB(A6).L  address of the first instruction of the TIB
; Out:   srwResult(A6).W  the result
; Uses:  D0-D7, A0-A4, A6. D2-D7, A2-A4 and A6 get the values that SCSIMgr saved
; Name:  ours (Apple: NewSCSIRBlind, SCSIMgrOld.a:497)
;---------------------------------------------------------------------------------------------------
DoSCSIRBlind:
        BSET      #$F,D4

;---------------------------------------------------------------------------------------------------
; DoSCSIRead                                                                                $02679A
;
; FUNCTION SCSIRead, SCSIRBlind, SCSIWrite, SCSIWBlind (tibPtr: Ptr): OSErr. Moves data as a small
; program tells it. This program is the TIB: a list of instructions of 10 bytes, each with an
; operation code and 2 parameters.
;
; SCSIRead and SCSIRBlind start here. They start the DMA mode of the chip one time for the full TIB.
; The write operations come in at SCSIRunTIB.
;
; In:    D4.W  bit 15 = 1: blind
;        D7.L  0
;        A3.L  SCSI chip
;        srwTIB(A6).L  address of the first instruction of the TIB
; Out:   srwResult(A6).W  0, scBadparmsErr, or an error of SCSITransfer
; Uses:  D0-D7, A0-A4, A6. D2-D7, A2-A4 and A6 get the values that SCSIMgr saved
; Name:  ours (Apple: NewSCSIRead, SCSIMgrOld.a:500)
; Apple: OS/SCSIMgr/SCSIMgrOld.a:500-593 (a later version)
; Doc:   Inside Macintosh: Devices, SCSI Manager
;---------------------------------------------------------------------------------------------------
DoSCSIRead:
        MOVE.B    D7,D4                         ; low byte 0 = read
        MOVE.B    #iIO,sTCR(A3)                 ; the phase Data In: the device sends
        MOVE.B    #iDMA,sMR(A3)
        MOVE.B    D7,sIDMArx(A3)                ; any write here starts the DMA read
SCSIRunTIB:
        ; D4 gives the operation to SCSITransfer. Low byte: $FF = write, 0 = read, 1 = compare. Bit
        ; 15 = 1 for a transfer without a test before each byte.
        MOVEQ     #bDMAR,D3                     ; D3 is the bit for the BTST of the DMA request
        MOVEA.L   srwTIB(A6),A1                 ; A1 = the instruction
        ; The loop: get one instruction and do it.
DoSCSIRead.next:
        MOVEA.L   scParam1(A1),A2               ; A2 = parameter 1, usually the address of the data
        MOVE.W    scOpcode(A1),D0
        MOVE.L    scParam2(A1),D2               ; D2 = parameter 2, usually the number of bytes
        SUBQ.W    #1,D0
        BEQ.S     DoSCSIRead.inc                ; 1 = scInc
        SUBQ.W    #1,D0
        BEQ.S     DoSCSIRead.noInc              ; 2 = scNoInc
        SUBQ.W    #1,D0
        BEQ.S     DoSCSIRead.add                ; 3 = scAdd
        SUBQ.W    #1,D0
        BEQ.S     DoSCSIRead.move               ; 4 = scMove
        SUBQ.W    #1,D0
        BEQ.S     DoSCSIRead.loop               ; 5 = scLoop
        SUBQ.W    #1,D0
        BEQ.S     DoSCSIRead.nop                ; 6 = scNop
        SUBQ.W    #1,D0
        BEQ.S     DoSCSIRead.tibDone            ; 7 = scStop: D0 = 0, no error
        SUBQ.W    #1,D0
        BEQ.S     DoSCSIRead.comp               ; 8 = scComp
        MOVEQ     #scBadparmsErr,D0             ; all other codes
        BRA.S     DoSCSIRead.tibDone
        ; scInc: move the data, then add the count to the address in the TIB. A loop thus gets the
        ; next block each time.
DoSCSIRead.inc:
        BSR.W     SCSITransfer
        BNE.S     DoSCSIRead.tibDone            ; an error ends the TIB
        ADD.L     D2,scParam1(A1)               ; the TIB of the caller changes
        BRA.S     DoSCSIRead.nop
DoSCSIRead.noInc:
        BSR.W     SCSITransfer                  ; scNoInc: move the data, the address stays the same
        BNE.S     DoSCSIRead.tibDone
        BRA.S     DoSCSIRead.nop
DoSCSIRead.add:
        ADD.L     D2,(A2)                       ; scAdd: add a number to a long in memory
        BRA.S     DoSCSIRead.nop
DoSCSIRead.move:
        MOVEA.L   D2,A0                         ; scMove: copy a long to the address in parameter 2
        MOVE.L    (A2),(A0)
        BRA.S     DoSCSIRead.nop
        ; scLoop: count down and go back (parameter 1 is the distance). This has 2 errors.
        ; When the count comes to 0, the code does not continue with the next instruction. It stops,
        ; and returns no error. Thus all instructions after a completed loop, also more data blocks,
        ; have no effect.
        ; And a count of 0 at the start causes 2^32 cycles of the loop.
        ; The patch PB208 corrects the first error (PatchIIROM.a:1220), Apple's 1994 source both
        ; (SCSIMgrOld.a:571-578).
DoSCSIRead.loop:
        SUBQ.L    #1,D2
        BEQ.S     DoSCSIRead.stop               ; completed: stop
        MOVE.L    D2,scParam2(A1)               ; the TIB of the caller changes
        ADDA.L    A2,A1                         ; to the first instruction of the loop
        BRA.S     DoSCSIRead.next
DoSCSIRead.stop:
        MOVEQ     #0,D0                         ; no error
        BRA.S     DoSCSIRead.tibDone
        ; scComp: compare the data with the memory. This has an error: the code does not set D4
        ; back.
        ; Thus all transfers after a scComp in the same TIB also compare, and they do not store
        ; data. The 1994 source clears the flag (SCSIMgrOld.a:523).
DoSCSIRead.comp:
        MOVE.B    #1,D4
        BRA.S     DoSCSIRead.inc
DoSCSIRead.nop:
        ADDA.W    #scSize,A1                    ; the next instruction
        BRA.S     DoSCSIRead.next
DoSCSIRead.tibDone:
        MOVE.B    D7,sMR(A3)                    ; DMA mode off
        MOVE.B    D7,sICR(A3)                   ; release the data signals
        MOVE.W    D0,srwResult(A6)
        MOVEQ     #4,D0                         ; 4 argument bytes
        BRA.W     SCSIExit

;---------------------------------------------------------------------------------------------------
; DoSCSIComplete                                                                            $02682C
;
; FUNCTION SCSIComplete (VAR stat, message: INTEGER; wait: LONGINT): OSErr. Ends an operation: it
; gets the status byte and the message byte from the device. If the device is in a different phase,
; the routine removes or sends bytes until the status comes. Then the result is scComplPhaseErr.
;
; If no message follows the status, the routine ends with the error of SCSIGetMessage. At the end
; G_State is always 0. After an error, the device can have the bus.
;
; In:    D7.L  0
;        A3.L  SCSI chip
;        A4.L  global variables
;        scoWait(A6).L     time limit in ticks
;        scoMessage(A6).L  address for the message
;        scoStat(A6).L     address for the status
; Out:   scoResult(A6).W   0, scCommErr, scPhaseErr, or scComplPhaseErr
; Uses:  D0-D7, A0-A4, A6. D2-D7, A2-A4 and A6 get the values that SCSIMgr saved
; Apple: OS/SCSIMgr/SCSIMgrOld.a:603-657
; Name:  Apple, SCSIMgrOld.a:603
;---------------------------------------------------------------------------------------------------
DoSCSIComplete:
        MOVE.W    D7,-(SP)                      ; (SP) = result: no error
        MOVE.B    D7,sMR(A3)                    ; DMA mode off
        MOVE.L    Ticks,D4
        ADD.L     scoWait(A6),D4                ; D4 = the time limit, in ticks
DoSCSIComplete.getStat:
        MOVEQ     #0,D2
        BSR.W     SCSIGetStatus
        BEQ.S     DoSCSIComplete.haveStat
        CMPI.B    #scPhaseErr,D0
        BNE.S     DoSCSIComplete.error          ; scCommErr: no REQ, or REQ stays on
        BSR.W     SCSICyclePhase                ; the device is in a different phase
        BEQ.S     DoSCSIComplete.error          ; D0 = 0: the status phase came in this moment
        MOVE.W    D0,(SP)                       ; keep this error, also if the status comes after this
DoSCSIComplete.error:
        CMP.L     Ticks,D4
        BHI.S     DoSCSIComplete.getStat        ; try again
        ; No more time: the last error is the result. If D0 is 0 from SCSICyclePhase, the result is
        ; 0, although no status came.
        MOVE.W    D0,(SP)
        BRA.S     DoSCSIComplete.complDone
DoSCSIComplete.haveStat:
        MOVEA.L   scoStat(A6),A1                ; address for the status
        MOVE.W    D2,(A1)
        BSR.W     SCSIGetMessage
        BEQ.S     DoSCSIComplete.haveMsg        ; the message came
        MOVE.W    D0,(SP)
        BRA.S     DoSCSIComplete.complDone
DoSCSIComplete.haveMsg:
        MOVEA.L   scoMessage(A6),A1             ; address for the message
        MOVE.W    D2,(A1)
DoSCSIComplete.complDone:
        MOVE.W    (SP)+,scoResult(A6)
        MOVE.B    D7,G_State(A4)                ; release the bus
        MOVEQ     #12,D0                        ; 12 argument bytes
        BRA.S     SCSIExit

;---------------------------------------------------------------------------------------------------
; DoSCSIMsgIn                                                                               $02687C
;
; FUNCTION SCSIMsgIn (VAR message: INTEGER): OSErr. Gets a message byte from the device.
;
; In:    smiMessage(A6).L  address for the message
; Out:   smiResult(A6).W  0, scCommErr or scPhaseErr. After an error there is no message
; Uses:  D0-D7, A0-A4, A6.
;        D2-D7, A2-A4 and A6 get the values that SCSIMgr saved
; Name:  Apple, SCSIMgrOld.a:668
;---------------------------------------------------------------------------------------------------
DoSCSIMsgIn:
        BSR.W     SCSIGetMessage
        BNE.S     DoSCSIMsgIn.msgDone
        MOVEA.L   smiMessage(A6),A1             ; address for the message
        MOVE.W    D2,(A1)
DoSCSIMsgIn.msgDone:
        MOVE.W    D0,smiResult(A6)
        MOVEQ     #4,D0                         ; 4 argument bytes
        BRA.S     SCSIExit

;---------------------------------------------------------------------------------------------------
; DoSCSIMsgOut                                                                              $026890
;
; FUNCTION SCSIMsgOut (message: INTEGER): OSErr. Sends a message byte to the device.
;
; In:    smoMessage(A6).W  the message, in the low byte
; Out:   smoResult(A6).W  0, scCommErr or scPhaseErr
; Uses:  D0-D7, A0, A2-A4, A6.
;        D2-D7, A2-A4 and A6 get the values that SCSIMgr saved
; Name:  Apple, SCSIMgrOld.a:688
;---------------------------------------------------------------------------------------------------
DoSCSIMsgOut:
        MOVE.W    smoMessage(A6),D2
        BSR.W     SCSISendMessage
        MOVE.W    D0,smoResult(A6)
        MOVEQ     #2,D0                         ; 2 argument bytes
        BRA.S     SCSIExit

;---------------------------------------------------------------------------------------------------
; DoSCSIReselect                                                                            $0268A0
;
; The selectors 14 and 15, SCSIReselect and SCSIReselAtn. They wait until a device that left the bus
; comes back: a reselection. SCSIReselAtn also sets the ATN signal in its answer. If the device
; comes, the caller has the bus.
;
; Apple did not permit programs to use these routines, and removed them from the documents before
; Inside Macintosh V came out. The routine that does the work has an error (see SCSIWaitResel).
;
; In:    D1.W  selector
;        srlWait(A6).W  time limit in ms
; Out:   srlResult(A6).W  0, or scCommErr
; Uses:  D0-D7, A0, A2-A4, A6. D2-D7, A2-A4 and A6 get the values that SCSIMgr saved
; Name:  ours. The names of the selectors are those of Apple's list of traps (Tech Info Library
;        2455)
; Doc:   Technical Note DV 14, 'SCSI Bugs'
;---------------------------------------------------------------------------------------------------
DoSCSIReselect:
        MOVEQ     #0,D3                         ; D3 = 0: without ATN
        CMPI.W    #$F,D1
        BNE.S     DoSCSIReselect.noAtn          ; SCSIReselect
        MOVEQ     #1,D3                         ; SCSIReselAtn
DoSCSIReselect.noAtn:
        MOVE.W    srlWait(A6),D6                ; the time limit
        BSR.W     SCSIWaitResel
        BNE.S     DoSCSIReselect.done           ; no device came
        MOVE.B    #1,G_State(A4)                ; the caller has the bus
DoSCSIReselect.done:
        MOVE.W    D0,srlResult(A6)
        MOVEQ     #2,D0                         ; 2 argument bytes
        BRA.S     SCSIExit

;---------------------------------------------------------------------------------------------------
; DoSCSIDisconnect                                                                          $0268C2
;
; The selector 16, SCSIDisconnect. Releases the SCSI Manager for a different caller, while a device
; works on a command without the bus. It does nothing to the chip.
;
; As for SCSIReselect, Apple did not permit programs to use it.
;
; In:    A4.L  global variables
; Out:   sdcResult(A6).W  0
; Uses:  D0, D2-D7, A0, A2-A4, A6. D2-D7, A2-A4 and A6 get the values that SCSIMgr saved
; Name:  ours. The name of the selector is that of Apple's list of traps (Tech Info Library 2455)
; Doc:   Technical Note DV 14, 'SCSI Bugs'
;---------------------------------------------------------------------------------------------------
DoSCSIDisconnect:
        MOVEQ     #0,D0                         ; also: no argument bytes
        MOVE.B    D0,G_State(A4)
        MOVE.W    D0,sdcResult(A6)
SCSIExit:
        ; The end of all routines of the SCSI Manager. D0 = the number of argument bytes (Apple:
        ; SCSIStdExit, SCSIMgrOld.a:696).
        MOVEM.L   (SP)+,D2-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0                      ; return address
        ADDA.W    D0,SP                         ; only the result stays on the stack
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SCSIArbitrate                                                                             $0268D8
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
; Name:  ours (Apple: Arbitrate, SCSIMgrOld.a:712)
; Apple: OS/SCSIMgr/SCSIMgrOld.a:712-744
;---------------------------------------------------------------------------------------------------
SCSIArbitrate:
        MOVE.B    G_ID(A4),sODR(A3)
SCSIArbitrate.again:
        MOVE.B    D7,sMR(A3)                    ; stop the try before
        MOVEQ     #0,D1
        MOVE.W    TimeSCSIDB,D1                 ; the count for 1 ms
        LSL.L     #8,D1                         ; 256 ms
        MOVE.L    D1,D5
        SWAP      D5                            ; D5 = the high word
        MOVE.B    #iARB,sMR(A3)
SCSIArbitrate.wait:
        BTST      #bAIP,sICR(A3)                ; the chip waits for a free bus, and then it starts
        DBNE      D1,SCSIArbitrate.wait
        DBNE      D5,SCSIArbitrate.wait
        BNE.S     SCSIArbitrate.runs            ; it started
        MOVE.B    D7,sMR(A3)
        MOVEQ     #scArbNBErr,D0
        RTS
SCSIArbitrate.runs:
        BSR.W     SCSIBusDelay                  ; wait until the signals are stable
        BTST      #bLA,sICR(A3)                 ; a different device got the bus
        BNE.S     SCSIArbitrate.again
        MOVEQ     #0,D0
        MOVEQ     #0,D2
        MOVE.B    sCDR(A3),D0                   ; all IDs
        MOVE.B    G_ID(A4),D2
        EOR.B     D2,D0                         ; without the ID of this Macintosh
        CMP.W     D0,D2
        BCS.S     SCSIArbitrate.again           ; there is a higher ID
        BTST      #bLA,sICR(A3)                 ; look again
        BNE.S     SCSIArbitrate.again
        MOVEQ     #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; SCSISelectDev                                                                             $026932
;
; Selects a device on the SCSI bus and waits until it sets BSY.
;
; In:    D0.L  SCSI ID of the device. Bit 31 = 1: set the ATN signal
;        D6.W  time limit in ms
;        D7.L  0
;        A3.L  SCSI chip
;        A4.L  global variables
; Out:   D0.L  0, or scCommErr if the device does not set BSY. Z flag agrees
; Uses:  D0-D5, A0
; Name:  ours (Apple: Select, SCSIMgrOld.a:754)
; Apple: OS/SCSIMgr/SCSIMgrOld.a:754-791
;---------------------------------------------------------------------------------------------------
SCSISelectDev:
        LEA       sICR(A3),A0
        MOVEQ     #1,D1
        LSL.B     D0,D1                         ; D1 = bit of the device
        MOVE.L    D0,D3                         ; keep bit 31
        MOVE.B    #iSEL,(A0)
        BSR.W     SCSIBusDelay
        MOVE.B    G_ID(A4),D2
        MOVE.B    D7,sTCR(A3)                   ; I/O = 0: this Macintosh controls the bus
        OR.B      D2,D1                         ; the bits of the 2 IDs
        MOVE.B    D1,sODR(A3)
        MOVE.B    #iBSY+iSEL+iDB,D4
        TST.L     D3
        BPL.S     SCSISelectDev.signals         ; without ATN
        ORI.B     #iATN,D4
SCSISelectDev.signals:
        MOVE.B    D4,(A0)                       ; SEL, BSY and the IDs
        MOVE.B    D7,sMR(A3)                    ; the arbitration is complete
        MOVE.B    D7,sSER(A3)                   ; no interrupt if a device selects this Macintosh
        BCLR      #3,D4                         ; iBSY off: the device must set BSY
        MOVE.B    D4,(A0)
        BSR.W     SCSIBusDelay
        MOVE.W    D6,D1                         ; time limit
        BSR.W     wfbsy
        BNE.S     SCSISelectDev.noDevice        ; no device
        BSR.W     SCSIBusDelay
        ANDI.B    #iBSY+iATN,D4                 ; SEL and the IDs off, ATN stays
        MOVE.B    D4,(A0)
        MOVEQ     #0,D0
        RTS
SCSISelectDev.noDevice:
        MOVE.B    D7,(A0)                       ; release all signals
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; SCSIWaitResel                                                                             $02698C
;
; Waits until a device selects this Macintosh again, after it left the bus. Such a device sets SEL,
; I/O and the data bits of the 2 IDs. The Macintosh answers with BSY, and the device then releases
; SEL. The routine does not tell which device it was.
;
; There is an error. After the answer, the Macintosh must release BSY: the device holds this signal
; then. The code clears bit 6 of the value for sICR, but BSY is bit 3 there. Bit 6 is its position
; in the register sCSR. Thus the Macintosh continues to set BSY until a later routine writes a new
; value.
;
; In:    D3.B  1 = also set the ATN signal, 0 = do not
;        D4.L  the high word is 0
;        D6.W  time limit in ms
;        A3.L  SCSI chip
;        A4.L  global variables
; Out:   D0.L  0, or scCommErr if no device came. Z flag agrees
; Uses:  D0, D1, D4, D6
; Name:  ours
; Doc:   NCR 5380 Design Manual, 8.1 Selection/Reselection
;---------------------------------------------------------------------------------------------------
SCSIWaitResel:
        ; D4 = 5/8 of TimeSCSIDB. The loop below is longer than the one that measured TimeSCSIDB.
        ; Thus one cycle of the loop at .ms is approximately 1 ms.
        MOVE.W    TimeSCSIDB,D4
        MOVE.L    D4,D0
        LSL.L     #2,D0
        ADD.L     D0,D4                         ; 5 times
        LSR.L     #3,D4                         ; divided by 8
SCSIWaitResel.ms:
        MOVE.W    D4,D1
        ; SEL and I/O on, and RST, BSY, REQ, MSG and C/D off. Bit 0 is the parity signal, which can
        ; have any value.
SCSIWaitResel.look:
        MOVE.B    sCSR(A3),D0
        ANDI.B    #$FE,D0
        CMPI.B    #aIO+aSEL,D0
        BEQ.S     SCSIWaitResel.ids
SCSIWaitResel.no:
        DBF       D1,SCSIWaitResel.look
        DBF       D6,SCSIWaitResel.ms
        MOVEQ     #scCommErr,D0
        RTS
SCSIWaitResel.ids:
        MOVE.B    sCDR(A3),D0                   ; the data bus
        AND.B     G_ID(A4),D0
        BEQ.S     SCSIWaitResel.no              ; not the ID of this Macintosh
        MOVE.B    sCSR(A3),D0                   ; look again: the signals must be the same after the read of the IDs
        ANDI.B    #$FE,D0
        CMPI.B    #aIO+aSEL,D0
        BNE.S     SCSIWaitResel.no
        MOVE.B    #iBSY,D4
        TST.B     D3
        BEQ.S     SCSIWaitResel.answer          ; without ATN
        ORI.B     #iATN,D4
SCSIWaitResel.answer:
        MOVE.B    D4,sICR(A3)
SCSIWaitResel.selOn:
        BTST      #bSEL,sCSR(A3)                ; wait until the device releases SEL. No time limit
        BNE.S     SCSIWaitResel.selOn
        BCLR      #bBSY,D4                      ; wrong: BSY is bit 3 here
        MOVE.B    D4,sICR(A3)
        MOVEQ     #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; SCSISendCmd                                                                               $0269EE
;
; Sends the bytes of a command block. The code makes the ACK signal for each byte. Each wait for REQ
; has a limit of 256 ms.
;
; The routine returns immediately after the last byte. A newer version then waits for a different
; phase. The limit is 256 ms or more. A tape drive of Apple sets REQ one time more after a command
; of 10 bytes, and a fast processor takes that for the next phase (SCSIMgrOld.a:823-841).
;
; In:    A2.L  the bytes
;        D2.W  number of bytes, not 0
;        D7.L  0
;        A3.L  SCSI chip
; Out:   D0.L  0, scCommErr (no REQ, or REQ stays on), or scPhaseErr (the device does not want a
;              command). Z flag agrees
; Uses:  D0-D2, D5, A2
; Name:  ours (Apple: SendCMD, SCSIMgrOld.a:800)
; Apple: OS/SCSIMgr/SCSIMgrOld.a:800-845. That version also waits for the end of the phase.
;---------------------------------------------------------------------------------------------------
SCSISendCmd:
        MOVE.B    #iCD,sTCR(A3)                 ; the command phase
        BSR.W     SCSIWaitReq
        BNE.S     SCSISendCmd.exit
        BSR.W     SCSICheckPhase
        BNE.S     SCSISendCmd.exit
        SUBQ.L    #1,D2
SCSISendCmd.byte:
        MOVE.B    (A2)+,sODR(A3)
        MOVE.B    #iDB,sICR(A3)                 ; send the byte
        BSR.W     SCSIWaitReq                   ; the device wants it
        BNE.S     SCSISendCmd.exit
        MOVE.B    #iACK+iDB,sICR(A3)
        BSR.W     SCSIWaitNoReq                 ; the device has the byte
        BNE.S     SCSISendCmd.exit
        MOVE.B    D7,sICR(A3)                   ; ACK off
        DBF       D2,SCSISendCmd.byte
        MOVEQ     #0,D0
SCSISendCmd.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; SCSITransfer                                                                              $026A28
;
; Moves the data of one TIB instruction, with the DMA mode of the chip. The processor moves each
; byte. The device sets REQ, and the chip answers with ACK.
;
; Polled: the code looks at the DMA request bit before each byte. It uses the addresses at SCSIDMA.
;         Blind: the code looks only before the first byte. It uses the addresses at SCSIHsk. There
;         the hardware holds
;         the processor until the chip has the next byte. If the byte does not come, the hardware
;         gives a bus error. Thus the routine puts SCSIBusErr in the vector during the transfer.
;
; There are 2 errors after a write operation: see at .wrEnd. After a read operation, the routine
; returns immediately. The later patches wait there until REQ is off or the phase changes
; (PatchIIROM.a:1400-1404).
;
; The register A4 becomes the address of the Bus and Status register. The caller does not use the
; global variables after this.
;
; In:    D2.L  number of bytes
;        A2.L  address in memory
;        D0.W  0
;        D3.L  6 = bDMAR
;        D4.W  low byte $FF = write, 0 = read, 1 = compare. Bit 15 = blind
;        D7.L  0
;        A3.L  SCSI chip
;        A6.L  frame of SCSIMgr
; Out:   D0.W  0, or scPhaseErr, scCompareErr, scBusTOErr. Z flag agrees
;        D2.L  number of bytes, as before
; Uses:  D0, D1, D5, A0, A2, A4
; Name:  ours (Apple: DataXfer, PatchIIROM.a:1242)
; Apple: Patches/PatchIIROM.a:1242-1411 (the corrected version)
; Doc:   Inside Macintosh: Devices, Using the SCSI Manager (polled and blind transfers)
;---------------------------------------------------------------------------------------------------
SCSITransfer:
        LEA       sBSR(A3),A4
        TST.L     D2
        BEQ.W     SCSITransfer.return           ; no bytes: no error
        MOVEM.L   D2/A1,-(SP)
        MOVE.L    BusErrVct,-scBusErrSave(A6)
        LEA       SCSIBusErr(PC),A0
        MOVE.L    A0,BusErrVct
        TST.B     D4
        BPL.S     SCSITransfer.waitByte         ; read or compare
        ; Write: wait for REQ, then start the DMA mode. This loop and the next ones have no time
        ;        limit: a device that stops here stops the Macintosh.
SCSITransfer.waitReq:
        BTST      #bREQ,sCSR(A3)
        BEQ.S     SCSITransfer.waitReq
        MOVE.B    D7,sTCR(A3)                   ; the phase Data Out: the device receives
        MOVE.B    #iDMA,sMR(A3)
        MOVE.B    #iDB,sICR(A3)                 ; the chip sends its data register
        MOVE.B    D7,sDMAtx(A3)                 ; any write here starts the DMA write
        BRA.S     SCSITransfer.phase
        ; Read: the DMA mode is on. Wait for a byte, or for a REQ. After a REQ, test the phase.
SCSITransfer.waitByte:
        BTST      D3,(A4)
        BNE.S     SCSITransfer.start            ; the first byte is there
        ; The code comes here only if the first look finds no byte in the chip. If the device is
        ; faster, this test does not run.
        BTST      #bREQ,sCSR(A3)
        BEQ.S     SCSITransfer.waitByte
SCSITransfer.phase:
        BTST      #bPM,(A4)
        BNE.S     SCSITransfer.start            ; the correct phase
        MOVEQ     #scPhaseErr,D0
        BRA.W     SCSITransfer.exit
SCSITransfer.start:
        TST.W     D4
        BMI.S     SCSITransfer.blind            ; blind
        ; D2 and D5 = low and high word of the number of bytes minus 1, for 2 DBF instructions.
        ; Select one of 3 loops.
        SUBQ.L    #1,D2
        MOVE.L    D2,D5
        SWAP      D5
        MOVEA.L   SCSIDMA,A1
        TST.B     D4                            ; the flags are for the 2 branches
        BMI.S     SCSITransfer.wrByte           ; write
        LEA       sIDR(A1),A0                   ; LEA keeps the flags
        BEQ.S     SCSITransfer.rdByte           ; 0 = read
        ; Polled compare. It reads all bytes, also after a difference.
SCSITransfer.cmpByte:
        BTST      D3,(A4)
        BEQ.S     SCSITransfer.cmpPhase         ; no byte
        MOVE.B    (A0),D1
        CMP.B     (A2)+,D1
        BEQ.S     SCSITransfer.cmpNext
        MOVEQ     #scCompareErr,D0
SCSITransfer.cmpNext:
        DBF       D2,SCSITransfer.cmpByte
        DBF       D5,SCSITransfer.cmpByte
        BRA.S     SCSITransfer.exit
SCSITransfer.cmpPhase:
        BTST      #bPM,(A4)
        BNE.S     SCSITransfer.cmpByte          ; the phase is correct: wait
        BRA.S     SCSITransfer.rdError
        ; Polled read.
SCSITransfer.rdByte:
        BTST      D3,(A4)
        BEQ.S     SCSITransfer.rdPhase
        MOVE.B    (A0),(A2)+
        DBF       D2,SCSITransfer.rdByte
        DBF       D5,SCSITransfer.rdByte
        BRA.S     SCSITransfer.exit
SCSITransfer.rdPhase:
        BTST      #bPM,(A4)
        BNE.S     SCSITransfer.rdByte           ; the phase is correct: wait
SCSITransfer.rdError:
        MOVEQ     #scPhaseErr,D0                ; the device has no more data
        BRA.S     SCSITransfer.exit
        ; Polled write.
SCSITransfer.wrByte:
        BTST      D3,(A4)
        BEQ.S     SCSITransfer.wrPhase
        MOVE.B    (A2)+,(A1)
        DBF       D2,SCSITransfer.wrByte
        DBF       D5,SCSITransfer.wrByte
        BRA.S     SCSITransfer.wrEnd
SCSITransfer.wrPhase:
        BTST      #bPM,(A4)
        BNE.S     SCSITransfer.wrByte           ; the phase is correct: wait
        MOVEQ     #scPhaseErr,D0
        BRA.S     SCSITransfer.dmaOff
        ; Blind transfers. The code waits for the first byte, but not for the bytes after it.
SCSITransfer.blind:
        MOVEA.L   SCSIHsk,A1
        LEA       sIDR(A1),A0
SCSITransfer.firstByte:
        BTST      D3,(A4)
        BEQ.S     SCSITransfer.firstByte
        TST.B     D4
        BEQ.S     SCSITransfer.blindRead        ; 0 = read
        BMI.S     SCSITransfer.blindWrite       ; $FF = write
        BSR.S     SCSICompare
        BRA.S     SCSITransfer.exit
SCSITransfer.blindRead:
        BSR.S     SCSIReadFast
        BRA.S     SCSITransfer.exit
SCSITransfer.blindWrite:
        BSR.W     SCSIWriteFast
        ; The end of a write operation. The last byte is in the chip, but possibly the device does
        ; not have it. The code must wait until the chip wants one more byte, or until the phase
        ; changes.
        ; But the second branch is incorrect. It leaves the loop while the phase is correct, and
        ; stays in it after the phase changes. Thus there are 2 errors.
        ; First: if the device is slow, the DMA mode goes off before the device has the last byte.
        ; Second: after a bus error in a blind write, the phase can be different and the chip then
        ;         wants no byte. The loop does not end.
        ; The patch PB071 has BNE in place of BEQ (PatchIIROM.a:1056-1057, 1390-1394).
SCSITransfer.wrEnd:
        BTST      D3,(A4)
        BNE.S     SCSITransfer.dmaOff           ; the device has the byte
        BTST      #bPM,(A4)
        BEQ.S     SCSITransfer.wrEnd            ; the incorrect condition
        ; Each write instruction of the TIB ends the DMA mode here, and the next one starts it
        ; again. Thus an interrupt can make the time between 2 blocks long.
        ; This shows an error in Quantum disks of version 7.9: after 482 microseconds, the last byte
        ; of the block is not correct.
        ; The last patch for SCSIWBlind keeps the DMA mode on for the full TIB. It sends the first
        ; byte of the next block before it waits (PatchIIROM.a:1470-1504).
SCSITransfer.dmaOff:
        MOVE.B    D7,sMR(A3)                    ; DMA mode off
        MOVE.B    D7,sICR(A3)                   ; release the data signals
SCSITransfer.exit:
        MOVE.L    -scBusErrSave(A6),BusErrVct
        MOVEM.L   (SP)+,D2/A1
        TST.W     D0
SCSITransfer.return:
        RTS

;---------------------------------------------------------------------------------------------------
; SCSIBusErr                                                                                $026B26
;
; The bus error routine during a data transfer. A bus error here tells that the device did not send
; or get a byte in time. The routine does not continue the instruction that caused it. It removes
; the exception frame, makes a frame of 4 words, and goes with RTE to SCSIBusErrEnd. That routine
; returns to SCSITransfer in place of the transfer loop.
;
; There are 3 weak points. The patches of the ROM change all of them (PatchIIROM.a:1424-1464).
;
; First: there is no test of the address. A bus error of a NuBus card in an interrupt routine also
;        comes here. The stack is then that of the interrupt routine, and the RTS of SCSIBusErrEnd
;        gets an incorrect address from it.
;
; Second: there is no test of the frame. The code removes 46 words, the size of the long frame of
;         the 68020. The processor can also make a short one of 16 words, but not for a read
;         (MC68020 User's Manual, 6.4).
;
; Third: there is no other try. One slow byte ends the transfer. The patch tries 4 times more, with
;        a wait of 62 microseconds before each.
;
; In:    (SP)  the exception frame of the bus error, 46 words
;        A4.L  the Bus and Status register of the chip
; Out:   none. The code continues at SCSIBusErrEnd, with the SR of the transfer
; Uses:  D0
; Name:  ours (Apple: BusErrHandler, PatchIIROM.a:1424)
;---------------------------------------------------------------------------------------------------
SCSIBusErr:
        MOVE.W    (SP),D0                       ; SR at the time of the error
        ADDA.W    #46*2,SP                      ; remove the long frame
        CLR.W     -(SP)                         ; the format word: format 0, 4 words
        PEA       SCSIBusErrEnd(PC)             ; the new PC
        MOVE.W    D0,-(SP)
        RTE

;---------------------------------------------------------------------------------------------------
; SCSIBusErrEnd                                                                             $026B36
;
; Gives the result after a bus error. The stack is as in the transfer loop that had the error
; (SCSICompare, SCSIReadFast or SCSIWriteFast). Thus the RTS goes back to SCSITransfer.
;
; In:    A4.L  the Bus and Status register of the chip
; Out:   D0.L  scBusTOErr, or scPhaseErr if the device is in a different phase
; Uses:  D0
; Name:  ours (Apple: FinishErr, SCSIMgrHW.a:250)
;---------------------------------------------------------------------------------------------------
SCSIBusErrEnd:
        MOVEQ     #scBusTOErr,D0
        BTST      #bPM,(A4)
        BNE.S     SCSIBusErrEnd.exit            ; the phase is correct: the device is too slow
        MOVEQ     #scPhaseErr,D0                ; the device changed the phase
SCSIBusErrEnd.exit:
        RTS
SCSICmpLoop:
        ; The loop of SCSICompare. SCSICompare below starts it at its count instruction.
        MOVE.B    (A0),D1                       ; the next byte from the chip
        CMP.B     (A2)+,D1
        BEQ.S     SCSICompare
        MOVEQ     #scCompareErr,D0

;---------------------------------------------------------------------------------------------------
; SCSICompare                                                                               $026B4A
;
; Compares bytes from the device with bytes in memory, blind. It reads all bytes, also after a
; difference. If D5.W is not the high word of the number, the loop reads an incorrect number.
;
; In:    A0.L  read address for DMA data
;        A2.L  address in memory
;        D2.W, D5.W  low and high word of the number of bytes. SCSITransfer does not set D5
;        D0.L  0
; Out:   D0.L  0, or scCompareErr
; Uses:  D0-D2, D5, A2
; Name:  ours (Apple: ROMBlCmp1, PatchIIROM.a:1088)
;---------------------------------------------------------------------------------------------------
SCSICompare:
        DBF       D2,SCSICmpLoop
        DBF       D5,SCSICmpLoop
        RTS

;---------------------------------------------------------------------------------------------------
; SCSIReadFast                                                                              $026B54
;
; Reads bytes from the device to memory, blind, in blocks of 32 bytes. The code does not look at the
; chip before each byte, because the hardware holds the processor at the addresses of SCSIHsk.
;
; The chip has a data bus of 8 bits. The 68020 makes 4 accesses for each MOVE.L, at 4 addresses in
; sequence. The chip ignores the low address bits, thus all 4 come from the same data register.
;
; In:    A0.L  read address for DMA data
;        A2.L  address in memory
;        D2.L  number of bytes, not 0
; Out:   none
; Uses:  D1, D2, D5, A2
; Name:  ours (Apple: ROMBlRd1, PatchIIROM.a:1089. Later FastRead, SCSIMgrHW.a:1208)
; Doc:   Guide to the Macintosh Family Hardware, second edition, chapter 11
;---------------------------------------------------------------------------------------------------
SCSIReadFast:
        MOVEQ     #3,D5
        CMP.L     D5,D2
        BLS.S     SCSIReadFast.rest             ; 3 bytes or less: no blocks
        ; First move 0 to 3 bytes, until A2 is a multiple of 4. Then the RAM gets each long in one
        ; access.
        MOVE.L    A2,D1
        NEG.L     D1
        AND.L     D5,D1                         ; D1 = the number of these bytes
        SUB.L     D1,D2
        BRA.S     SCSIReadFast.align
SCSIReadFast.alignByte:
        MOVE.B    (A0),(A2)+
SCSIReadFast.align:
        DBF       D1,SCSIReadFast.alignByte
        MOVE.L    D2,D1                         ; D1 = the number of blocks
        LSR.L     #5,D1
        BEQ.S     SCSIReadFast.rest             ; less than 32 bytes
        SUBQ.L    #1,D1                         ; for the DBF
        MOVEQ     #$1F,D5
        AND.L     D5,D2                         ; D2 = number of bytes after the blocks
        MOVE.L    D1,D5
        SWAP      D5                            ; D5 = high word of the number of blocks - 1
SCSIReadFast.block:
        MOVE.L    (A0),(A2)+
        MOVE.L    (A0),(A2)+
        MOVE.L    (A0),(A2)+
        MOVE.L    (A0),(A2)+
        MOVE.L    (A0),(A2)+
        MOVE.L    (A0),(A2)+
        MOVE.L    (A0),(A2)+
        MOVE.L    (A0),(A2)+
        DBF       D1,SCSIReadFast.block
        DBF       D5,SCSIReadFast.block
        BRA.S     SCSIReadFast.rest
SCSIReadFast.byte:
        MOVE.B    (A0),(A2)+
SCSIReadFast.rest:
        DBF       D2,SCSIReadFast.byte          ; the bytes after the blocks
        RTS

;---------------------------------------------------------------------------------------------------
; SCSIWriteFast                                                                             $026B9C
;
; Writes bytes from memory to the device, blind, in blocks of 32 bytes. It is the same as
; SCSIReadFast in the other direction.
;
; In:    A1.L  write address for DMA data
;        A2.L  address in memory
;        D2.L  number of bytes, not 0
; Out:   none
; Uses:  D1, D2, D5, A2
; Name:  ours (Apple: ROMBlWr1, PatchIIROM.a:1090. Later FastWrite, SCSIMgrHW.a:861)
;---------------------------------------------------------------------------------------------------
SCSIWriteFast:
        MOVEQ     #3,D5
        CMP.L     D5,D2
        BLS.S     SCSIWriteFast.rest            ; 3 bytes or less: no blocks
        MOVE.L    A2,D1
        NEG.L     D1
        AND.L     D5,D1                         ; D1 = the number of bytes until A2 is a multiple of 4
        SUB.L     D1,D2
        BRA.S     SCSIWriteFast.align
SCSIWriteFast.alignByte:
        MOVE.B    (A2)+,(A1)
SCSIWriteFast.align:
        DBF       D1,SCSIWriteFast.alignByte
        MOVE.L    D2,D1                         ; D1 = the number of blocks
        LSR.L     #5,D1
        BEQ.S     SCSIWriteFast.rest            ; less than 32 bytes
        SUBQ.L    #1,D1
        MOVEQ     #$1F,D5
        AND.L     D5,D2                         ; D2 = number of bytes after the blocks
        MOVE.L    D1,D5
        SWAP      D5                            ; D5 = high word of the number of blocks - 1
SCSIWriteFast.block:
        MOVE.L    (A2)+,(A1)
        MOVE.L    (A2)+,(A1)
        MOVE.L    (A2)+,(A1)
        MOVE.L    (A2)+,(A1)
        MOVE.L    (A2)+,(A1)
        MOVE.L    (A2)+,(A1)
        MOVE.L    (A2)+,(A1)
        MOVE.L    (A2)+,(A1)
        DBF       D1,SCSIWriteFast.block
        DBF       D5,SCSIWriteFast.block
        BRA.S     SCSIWriteFast.rest
SCSIWriteFast.byte:
        MOVE.B    (A2)+,(A1)
SCSIWriteFast.rest:
        DBF       D2,SCSIWriteFast.byte         ; the bytes after the blocks
        RTS

;---------------------------------------------------------------------------------------------------
; SCSIGetStatus                                                                             $026BE4
;
; Gets the status byte from the device.
;
; In:    D7.L  0
;        A3.L  SCSI chip
; Out:   D2.B  the byte
;        D0.L  0, scCommErr, or scPhaseErr. Z flag agrees
; Uses:  D0-D2, D5
; Name:  Apple (GetStat, SCSIMgrOld.a:854)
; Apple: OS/SCSIMgr/SCSIMgrOld.a:854-869
;---------------------------------------------------------------------------------------------------
SCSIGetStatus:
        MOVE.B    #iCD+iIO,sTCR(A3)             ; the status phase
        BSR.W     SCSIWaitReq
        BNE.S     SCSIGetStatus.exit
        BSR.W     SCSICheckPhase
        BNE.S     SCSIGetStatus.exit
        MOVE.B    sCDR(A3),D2                   ; the byte
        MOVE.B    #iACK,sICR(A3)
        BSR.W     SCSIWaitNoReq                 ; the device sees the ACK
        BNE.S     SCSIGetStatus.exit
        MOVE.B    D7,sICR(A3)                   ; ACK off
        MOVEQ     #0,D0
SCSIGetStatus.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; SCSIGetMessage                                                                            $026C0C
;
; Gets a message byte from the device. The routine changes only the ACK bit of sICR. Thus the ATN
; signal stays as it is, if the caller wants to send a message after this.
;
; In:    A3.L  SCSI chip
; Out:   D2.L  the byte
;        D0.L  0, scCommErr, or scPhaseErr. Z flag agrees
; Uses:  D0-D2, D5
; Name:  Apple (GetMsg, SCSIMgrOld.a:876)
; Apple: OS/SCSIMgr/SCSIMgrOld.a:876-898
;---------------------------------------------------------------------------------------------------
SCSIGetMessage:
        MOVE.B    #iMSG+iCD+iIO,sTCR(A3)        ; the phase Message In
        BSR.W     SCSIWaitReq
        BNE.S     SCSIGetMessage.exit
        BSR.W     SCSICheckPhase
        BNE.S     SCSIGetMessage.exit
        MOVEQ     #0,D2
        MOVE.B    sCDR(A3),D2                   ; the byte
        MOVE.B    sICR(A3),D0
        BSET      #4,D0                         ; iACK on
        MOVE.B    D0,sICR(A3)
        BSR.W     SCSIWaitNoReq
        BNE.S     SCSIGetMessage.exit
        MOVE.B    sICR(A3),D0
        BCLR      #4,D0                         ; iACK off
        MOVE.B    D0,sICR(A3)
        MOVEQ     #0,D0
SCSIGetMessage.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; SCSISendMessage                                                                           $026C44
;
; Sends a message byte to the device. The first write to sICR also ends the ATN signal, which told
; the device that a message comes.
;
; In:    D2.B  the message
;        D7.L  0
;        A3.L  SCSI chip
; Out:   D0.L  0, scCommErr, or scPhaseErr. Z flag agrees
; Uses:  D0, D1, D5
; Name:  ours (Apple: SendMsg, SCSIMgrOld.a:904)
; Apple: OS/SCSIMgr/SCSIMgrOld.a:904-921
;---------------------------------------------------------------------------------------------------
SCSISendMessage:
        MOVE.B    #iMSG+iCD,sTCR(A3)            ; the phase Message Out
        BSR.W     SCSIWaitReq
        BNE.S     SCSISendMessage.exit
        BSR.W     SCSICheckPhase
        BNE.S     SCSISendMessage.exit
        MOVE.B    #iDB,sICR(A3)                 ; ATN off, data signals on
        MOVE.B    D2,sODR(A3)
        MOVE.B    #iACK+iDB,sICR(A3)
        BSR.S     SCSIWaitNoReq                 ; the device has the byte
        BNE.S     SCSISendMessage.exit
        MOVE.B    D7,sICR(A3)
        MOVEQ     #0,D0
SCSISendMessage.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; SCSIBusDelay                                                                              $026C70
;
; Waits 1/128 ms = 7.8 microseconds, until the signals of the bus are stable. TimeDBRA is the number
; of DBF instructions in 1 ms, which the startup code measured.
;
; In:    none
; Out:   none
; Uses:  D0
; Name:  ours (Apple: busdelay, SCSIMgrOld.a:931)
; Apple: OS/SCSIMgr/SCSIMgrOld.a:925-936
;---------------------------------------------------------------------------------------------------
SCSIBusDelay:
        MOVE.W    TimeDBRA,D0
        LSR.W     #7,D0
SCSIBusDelay.wait:
        DBF       D0,SCSIBusDelay.wait
        RTS

;---------------------------------------------------------------------------------------------------
; SCSIBusReset                                                                              $026C7C
;
; Resets the SCSI bus, and waits 275 ms until the devices are ready again. The reset signal is on
; for 1/8 ms, with no interrupts except that of the programmer's switch.
;
; In:    D7.L  0
;        A3.L  SCSI chip
; Out:   none
; Uses:  D0, D5
; Name:  ours, later ResetBus in SCSIMgrNew.a:244
;---------------------------------------------------------------------------------------------------
SCSIBusReset:
        MOVE.W    TimeDBRA,D0
        LSR.W     #3,D0                         ; 1/8 ms
        MOVE.W    SR,-(SP)
        ORI.W     #$700,SR
        MOVE.B    #iRST,sICR(A3)
SCSIBusReset.signal:
        DBF       D0,SCSIBusReset.signal
        MOVE.B    D7,sICR(A3)                   ; the reset signal off
        TST.B     sRESET(A3)                    ; a read operation here clears the interrupt that the reset makes
        MOVE.W    (SP)+,SR
        MOVE.W    TimeDBRA,D0
        MULU.W    #275,D0
        MOVE.L    D0,D5
        SWAP      D5                            ; D5 = the high word of the count
SCSIBusReset.ready:
        DBF       D0,SCSIBusReset.ready
        DBF       D5,SCSIBusReset.ready
        MOVE.B    D7,sMR(A3)                    ; the chip cleared it at iRST. Apple writes 0 to be sure (SCSIMgrNew.a:289)
        RTS

;---------------------------------------------------------------------------------------------------
; wfbsy                                                                                     $026CB6
;
; Waits until the device that the code selects sets its BSY signal.
;
; In:    D1.W  time limit in ms
;        A3.L  SCSI chip
; Out:   D0.L  0, or scCommErr after the time limit. Z flag agrees
; Uses:  D0, D1, D5
; Apple: OS/SCSIMgr/SCSIMgrOld.a:943-956
; Name:  Apple, SCSIMgrOld.a:943
;---------------------------------------------------------------------------------------------------
wfbsy:
        MULU.W    TimeSCSIDB,D1                 ; TimeSCSIDB is the count for 1 ms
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
; SCSIWaitNoReq                                                                             $026CD6
;
; Waits until the device releases its REQ signal. This shows that it has the byte, or that it saw
; the ACK.
;
; In:    A3.L  SCSI chip
; Out:   D0.L  0, or scCommErr after 256 ms. Z flag agrees
; Uses:  D0, D1, D5
; Name:  ours (Apple: wfnREQ, SCSIMgrOld.a:964)
; Apple: OS/SCSIMgr/SCSIMgrOld.a:964-979
;---------------------------------------------------------------------------------------------------
SCSIWaitNoReq:
        MOVEQ     #0,D1
        MOVE.W    TimeSCSIDB,D1
        LSL.L     #8,D1                         ; 256 times the count for 1 ms
        MOVE.L    D1,D5
        SWAP      D5                            ; D5 = high word
        MOVEQ     #0,D0
SCSIWaitNoReq.wait:
        BTST      #bREQ,sCSR(A3)
        DBEQ      D1,SCSIWaitNoReq.wait
        DBEQ      D5,SCSIWaitNoReq.wait
        BEQ.S     SCSIWaitNoReq.exit
        MOVEQ     #scCommErr,D0
SCSIWaitNoReq.exit:
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; SCSIWaitReq                                                                               $026CFA
;
; Waits until the device sets its REQ signal. This shows that it wants to send or get a byte.
;
; In:    A3.L  SCSI chip
; Out:   D0.L  0, or scCommErr after 256 ms. Z flag agrees
; Uses:  D0, D1, D5
; Name:  ours (Apple: wfREQ, SCSIMgrOld.a:987)
; Apple: OS/SCSIMgr/SCSIMgrOld.a:987-1002
;---------------------------------------------------------------------------------------------------
SCSIWaitReq:
        MOVEQ     #0,D1
        MOVE.W    TimeSCSIDB,D1
        LSL.L     #8,D1                         ; 256 times the count for 1 ms
        MOVE.L    D1,D5
        SWAP      D5                            ; D5 = high word
        MOVEQ     #0,D0
SCSIWaitReq.wait:
        BTST      #bREQ,sCSR(A3)
        DBNE      D1,SCSIWaitReq.wait
        DBNE      D5,SCSIWaitReq.wait
        BNE.S     SCSIWaitReq.exit
        MOVEQ     #scCommErr,D0
SCSIWaitReq.exit:
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; SCSICyclePhase                                                                            $026D1E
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
; Name:  ours (Apple: CyclePhase, SCSIMgrOld.a:1010)
; Apple: OS/SCSIMgr/SCSIMgrOld.a:1010-1050
;---------------------------------------------------------------------------------------------------
SCSICyclePhase:
        MOVE.W    D7,-(SP)                      ; (SP) = result
SCSICyclePhase.byte:
        BSR.S     SCSIWaitReq
        BEQ.S     SCSICyclePhase.request        ; the device wants to move a byte
        MOVE.W    D0,(SP)                       ; no REQ
        BRA.S     SCSICyclePhase.exit
SCSICyclePhase.request:
        BTST      #bPM,sBSR(A3)
        BEQ.S     SCSICyclePhase.otherPhase
        BRA.S     SCSICyclePhase.exit           ; the correct phase
        ; Set the phase in the chip to that of the device. I/O, C/D and MSG are bits 2 to 4 of sCSR
        ; and, in the same sequence, bits 0 to 2 of sTCR.
SCSICyclePhase.otherPhase:
        MOVE.B    sTCR(A3),D3                   ; D3 = the phase that the program wants
        MOVE.B    sCSR(A3),D2
        ASR.L     #2,D2
        ANDI.B    #7,D2
        MOVE.B    D2,sTCR(A3)
        BTST      #bIO,sCSR(A3)
        BEQ.S     SCSICyclePhase.send           ; the device wants a byte
        MOVE.B    sCDR(A3),D2                   ; read a byte, and ignore it
        MOVE.B    #iACK,sICR(A3)
        BRA.S     SCSICyclePhase.ack
SCSICyclePhase.send:
        MOVE.B    #iDB,sICR(A3)
        MOVE.B    #$EE,sODR(A3)
        MOVE.B    #iACK+iDB,sICR(A3)
SCSICyclePhase.ack:
        MOVE.W    #scComplPhaseErr,(SP)
        BSR.W     SCSIWaitNoReq
        BNE.S     SCSICyclePhase.exit           ; REQ stays on: scComplPhaseErr
        MOVE.B    D7,sICR(A3)
        MOVE.B    D3,sTCR(A3)                   ; the phase of the program again
        BSR.W     SCSIBusDelay
        BTST      #bPM,sBSR(A3)
        BEQ.S     SCSICyclePhase.byte           ; not yet: the next byte
SCSICyclePhase.exit:
        MOVE.W    (SP)+,D0
        RTS

;---------------------------------------------------------------------------------------------------
; SCSICheckPhase                                                                            $026D88
;
; Examines if the bus is in the phase that sTCR has.
;
; In:    A3.L  SCSI chip
; Out:   D0.L  0, or scPhaseErr. Z flag agrees
; Uses:  D0
; Name:  ours (Apple: CheckPhase, SCSIMgrOld.a:1058)
; Apple: OS/SCSIMgr/SCSIMgrOld.a:1058-1066
;---------------------------------------------------------------------------------------------------
SCSICheckPhase:
        MOVEQ     #0,D0
        BTST      #bPM,sBSR(A3)
        BNE.S     SCSICheckPhase.exit
        MOVEQ     #scPhaseErr,D0
SCSICheckPhase.exit:
        TST.W     D0
        RTS
