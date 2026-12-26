; 01A19C-SCSIMgr.s
; SCSI Manager and Time Manager (OS/SCSIMgr/SCSIMgrOld.a, OS/TimeMgr/TimeMgr.a)
; $01A19C-$01AA9C
;
; This module has 2 managers that have no relation. The SCSI Manager gives commands and data to the
; devices on the SCSI bus, through the 5380 chip. It knows no disks and no blocks. The drivers of
; the disks do that, and SCSIBoots in 00404C-SCSIBoot.s loads them. The Time Manager starts at
; InsTime. It calls a routine after a time in milliseconds. The disk driver .Sony uses it.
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
; not do this.
;
; PHASES. After the selection, the device controls the sequence. It shows with 3 signals which type
; of byte comes next (the phase), and sets REQ for each byte. For a command, a status or a message,
; the code writes the phase that it wants into the chip, and waits for REQ. Then SCSICheckPhase
; compares the 2 phases. If they are different, the result is scPhaseErr. In SCSIComplete,
; SCSICyclePhase then moves bytes without a use, until the device comes to the status phase or sets
; no REQ.
;
; DATA. The caller of SCSIRead or SCSIWrite gives a small program, the TIB. Each instruction has a
; word for the operation and 2 longs, usually the address and the number of bytes. There are 8
; operations, from scInc to scComp. SCSITransfer moves the data of one instruction. A polled
; transfer examines the chip before each byte. A blind transfer waits only for the first byte. After
; that, the hardware stops the processor until the chip is ready. If a byte does not come, there is
; a bus error. SCSITransfer puts SCSIBusErr into the vector, and this routine makes a result code.
;
; TIME MANAGER. The block at TimeVars has the queue of the tasks (MSQueue), the active task
; (TTAppoint) and the time in the timer (TTInt). The field tmCount of a task is the time in ms
; until its end. The value 0 tells that the task does not wait.
;
; All tasks use one timer, timer 2 of the VIA. TimeSelectTask finds the task with the shortest time,
; and TimeStartTimer starts the timer for it. The timer has 16 bits, thus one start is for a maximum
; of 83 ms. At its end, TimeTimer2Int subtracts TTInt from each task that waits. It starts the
; timer again, and then calls the routines of the tasks that are at their end. To operate again, a
; task needs a new call of PrimeTime.
;
; If the time of a new task is shorter than that of the active task, the timer must start again.
; PrimeTime puts the time since the last start into TTInt, and adds it to the new task. Then it
; calls TimeTimer2Int, as if the timer were at its end.
;
; FAULTS. DoSCSIGet, SCSISendCmd, DoSCSIRead, SCSITransfer, SCSIBusErr, RmvTime and PrimeTime have
; faults.

;---------------------------------------------------------------------------------------------------
; InitSCSIMgr                                                                               $01A19C
;
; Starts the SCSI Manager. It makes the block of global variables in the system heap, with a table
; of the addresses of the 24 routines. Then it gets the SCSI ID of this Macintosh from the parameter
; RAM, and resets the SCSI bus.
;
; The table is in RAM, and SCSIMgr reads it for each call. Thus a patch can replace one routine of
; the manager.
;
; In:    none
; Out:   SCSIGlobals
;        SCSIDrvrs  only the bit of this Macintosh is 1, and the startup code ignores this ID
; Uses:  D0-D2, A0, A1
; Apple: OS/SCSIMgr/SCSIMgrInit.a:161-486 (a later version)
; Map:   SCSISTUFF and INITSCSIMGR
;---------------------------------------------------------------------------------------------------
InitSCSIMgr:
SCSISTUFF:
        MOVEQ     #scgSize,D0
        _NewPtrSysClear
        BNE.S     InitSCSIMgr.exit              ; no memory: there is no SCSI Manager
        MOVE.L    A0,D0
        AND.L     Lo3Bytes,D0                   ; a clean address
        MOVEA.L   D0,A0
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
        ; Read byte 2 of the parameter RAM. Bits 0-2 are the ID, and bits 3-6 must be 1001. If not,
        ; the byte is not correct, and the ID becomes 7.
        MOVE.W    D7,-(SP)                      ; 2 bytes on the stack for the byte
        MOVEA.L   SP,A0
        MOVE.L    #$00010002,D0                 ; 1 byte, at address 2
        _ReadXPRam
        MOVE.B    (SP),D0
        ANDI.B    #$78,D0
        CMPI.B    #$48,D0
        BEQ.S     InitSCSIMgr.haveID            ; correct
        MOVE.B    #$48+scDefaultID,(SP)
        MOVEA.L   SP,A0
        MOVE.L    #$00010002,D0
        _WriteXPRam
InitSCSIMgr.haveID:
        MOVE.B    (SP),D0
        ANDI.B    #7,D0                         ; the ID
        MOVEQ     #1,D1
        LSL.B     D0,D1                         ; D1 = the bit for this ID
        MOVEA.L   SCSIGlobals,A0
        MOVE.B    D1,G_ID(A0)
        MOVE.B    D1,SCSIDrvrs
        ; SCSIReset. The 2 bytes of the parameter RAM stay on the stack. They are the space for the
        ; result.
        CLR.W     -(SP)                         ; scsiReset
        _SCSIDispatch
        ADDQ.L    #2,SP                         ; remove the result
InitSCSIMgr.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; SCSIMgr                                                                                   $01A206
;
; The trap _SCSIDispatch: the SCSI Manager. A word on the stack selects the routine. Programs call
; SCSIGet, SCSISelect, SCSICmd, then SCSIRead or SCSIWrite, and at the end SCSIComplete.
;
; The code from here to SCSIEntry has all the routines that a program can call. Each one starts with
; the registers from SCSIEntry. Each one puts its result, if it has one, in the frame and goes to
; SCSIExit with the number of argument bytes in D0.
;
; In:    4(SP).W  selector, 0 to 23
;        6(SP)    arguments of the routine, then 2 bytes for the result
; Out:   the result: 0, an error code, or 2 chip registers. The routine removes the selector and
;        the arguments.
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
        BSR.W     SCSIEntry                     ; make the frame and load the registers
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
        DC.W      DoSCSIRead-SCSIOffsets        ; 8   SCSIRBlind
        DC.W      DoSCSIWrite-SCSIOffsets       ; 9   SCSIWBlind
        DC.W      DoSCSIStat-SCSIOffsets        ; 10  SCSIStat
        DC.W      DoSCSISelect-SCSIOffsets      ; 11  SCSISelAtn
        DC.W      DoSCSIMsgIn-SCSIOffsets       ; 12  SCSIMsgIn
        DC.W      DoSCSIMsgOut-SCSIOffsets      ; 13  SCSIMsgOut
        DC.W      SCSIBadCall-SCSIOffsets       ; 14 to 23: no routine
        DC.W      SCSIBadCall-SCSIOffsets
        DC.W      SCSIBadCall-SCSIOffsets
        DC.W      SCSIBadCall-SCSIOffsets
        DC.W      SCSIBadCall-SCSIOffsets
        DC.W      SCSIBadCall-SCSIOffsets
        DC.W      SCSIBadCall-SCSIOffsets
        DC.W      SCSIBadCall-SCSIOffsets
        DC.W      SCSIBadCall-SCSIOffsets
        DC.W      SCSIBadCall-SCSIOffsets
SCSIBadCall:
        ; A selector that has no routine: system error 12.
        MOVEQ     #dsCoreErr,D0
        _SysError
SCSIMgr.forever:
        BRA.S     SCSIMgr.forever               ; it is not safe to continue
DoSCSIInstall:
        BRA.S     SCSIMgr.noArgs
DoSCSIStat:
        ; FUNCTION SCSIStat: INTEGER. Gives 2 registers of the chip: the high byte is Bus and
        ; Status, the low byte is Current SCSI Bus Status.
        MOVE.B    sBSR(A3),ssaResult(A6)
        MOVE.B    sCSR(A3),ssaResult+1(A6)
        BRA.S     SCSIMgr.noArgs
DoSCSIReset:
        ; FUNCTION SCSIReset: OSErr. Resets the bus and all devices on it. The bus is then free for
        ; the next program.
        BSR.W     SCSIBusReset
        MOVE.W    D7,srsetResult(A6)            ; the result is always 0
        MOVE.B    D7,G_State(A4)
        MOVE.W    D7,scgWord62(A4)
SCSIMgr.noArgs:
        MOVEQ     #0,D0                         ; no argument bytes
        BRA.W     SCSIExit
DoSCSIGet:
        ; FUNCTION SCSIGet: OSErr. Gets the bus for the caller. If a different program has it, the
        ; routine waits for 100 ms. Only code at interrupt level can release the bus during this
        ; time. If an interrupt routine calls SCSIGet while a program has the bus, the wait has no
        ; use: the program cannot continue. A driver that tries again and again stops the machine.
        ; This occurred with FileShare (SCSILinkPatch.a:136-152).
        ; There is an error: the test and the MOVE.B at .free are 2 instructions. If an interrupt
        ; routine calls SCSIGet between them, the 2 callers find the bus free. The second one starts
        ; its operation. The first one then gets scArbNBErr and clears G_State, although the bus is
        ; in use. The patch PMAB466 has one BSET for the test and the change, and it does not wait
        ; (PatchSEROM.a:1306-1318).
        MOVE.W    TimeSCCDB,D1
        MULU.W    #100,D1
        MOVE.L    D1,D5                         ; D5 = high word of the count
        SWAP      D5
SCSIMgr.wait:
        TST.B     G_State(A4)
        DBEQ      D1,SCSIMgr.wait
        DBEQ      D5,SCSIMgr.wait
        BEQ.S     SCSIMgr.free                  ; free
        MOVEQ     #scMgrBusyErr,D0
        BRA.S     SCSIMgr.getDone
SCSIMgr.free:
        MOVE.B    #1,G_State(A4)                ; reserve it
        BSR.W     SCSIArbitrate
        BEQ.S     SCSIMgr.getDone               ; no error
        MOVE.B    D7,G_State(A4)
SCSIMgr.getDone:
        MOVE.W    D0,sgtResult(A6)
        BRA.S     SCSIMgr.noArgs
DoSCSISelect:
        ; FUNCTION SCSISelect (targetID: INTEGER): OSErr, and SCSISelAtn. Selects a device.
        ; SCSISelAtn also sets the ATN signal, which tells the device that a message comes.
        MOVEQ     #0,D0
        CMPI.W    #scsiSelAtn,D1
        BNE.S     SCSIMgr.noAtn
        BSET      #$1F,D0                       ; bit 31 = with ATN
SCSIMgr.noAtn:
        MOVE.W    sslTarget(A6),D0              ; the ID
        MOVE.W    #250,D6                       ; time limit in ms
        BSR.W     SCSISelectDev
        BEQ.S     SCSIMgr.selDone
        MOVE.B    D7,G_State(A4)                ; no device: release the bus
SCSIMgr.selDone:
        MOVE.W    D0,sslResult(A6)
        MOVEQ     #2,D0                         ; 2 argument bytes
        BRA.W     SCSIExit
DoSCSICmd:
        ; FUNCTION SCSICmd (buffer: Ptr; count: INTEGER): OSErr. Sends a command block to the
        ; device.
        MOVEA.L   scdBuffer(A6),A2
        MOVE.W    scdCount(A6),D2               ; number of bytes
        BSR.W     SCSISendCmd
        BEQ.S     SCSIMgr.cmdDone
        MOVE.B    D7,G_State(A4)                ; error: release the bus
SCSIMgr.cmdDone:
        MOVE.W    D0,scdResult(A6)
        MOVEQ     #6,D0                         ; 6 argument bytes
        BRA.W     SCSIExit
DoSCSIWrite:
        ; FUNCTION SCSIRead, SCSIRBlind, SCSIWrite, SCSIWBlind (tibPtr: Ptr): OSErr. Moves data as a
        ; small program tells it. This program is the TIB: a list of instructions of 10 bytes, each
        ; with an operation code and 2 parameters.
        ; D4 gives the operation to SCSITransfer. Low byte: $FF = write, 0 = read, 1 = compare. Bit
        ; 15 = 1 for a transfer without a test before each byte (Apple: blind).
        ST        D4
DoSCSIRead:
        MOVEQ     #bDMAR,D3                     ; D3 is this bit number, and also the shift count for 64-byte blocks
        CMPI.W    #scsiRBlind,D1
        BLT.S     SCSIMgr.tib                   ; SCSIRead or SCSIWrite
        BSET      #$F,D4
SCSIMgr.tib:
        MOVEA.L   srwTIB(A6),A1                 ; A1 = the instruction
        TST.B     D4
        BMI.S     SCSIMgr.next                  ; a write operation starts the DMA mode for each instruction
        BSR.W     SCSIStartDMA                  ; a read operation starts it only here
        ; The loop: get one instruction and do it.
SCSIMgr.next:
        MOVEA.L   scParam1(A1),A2               ; A2 = parameter 1, usually the address of the data
        MOVE.W    scOpcode(A1),D0
        MOVE.L    scParam2(A1),D2               ; D2 = parameter 2, usually the number of bytes
        SUBQ.W    #1,D0
        BEQ.S     SCSIMgr.inc                   ; 1 = scInc
        SUBQ.W    #1,D0
        BEQ.S     SCSIMgr.noInc                 ; 2 = scNoInc
        SUBQ.W    #1,D0
        BEQ.S     SCSIMgr.add                   ; 3 = scAdd
        SUBQ.W    #1,D0
        BEQ.S     SCSIMgr.move                  ; 4 = scMove
        SUBQ.W    #1,D0
        BEQ.S     SCSIMgr.loop                  ; 5 = scLoop
        SUBQ.W    #1,D0
        BEQ.S     SCSIMgr.nop                   ; 6 = scNop
        SUBQ.W    #1,D0
        BEQ.S     SCSIMgr.stop                  ; 7 = scStop
        SUBQ.W    #1,D0
        BEQ.S     SCSIMgr.comp                  ; 8 = scComp
        MOVEQ     #scBadparmsErr,D0             ; all other codes
        BRA.S     SCSIMgr.tibDone
        ; scInc: move the data, then add the count to the address in the TIB. A loop thus gets the
        ; next block each time.
SCSIMgr.inc:
        BSR.W     SCSITransfer
        BNE.S     SCSIMgr.tibDone
        ADD.L     D2,scParam1(A1)               ; the TIB of the caller changes
        BRA.S     SCSIMgr.nop
SCSIMgr.noInc:
        BSR.W     SCSITransfer                  ; scNoInc: move the data, the address stays the same
        BNE.S     SCSIMgr.tibDone
        BRA.S     SCSIMgr.nop
SCSIMgr.add:
        ADD.L     D2,(A2)                       ; scAdd: add a number to a long in memory
        BRA.S     SCSIMgr.nop
SCSIMgr.move:
        MOVEA.L   D2,A0                         ; scMove: copy a long to the address in parameter 2
        MOVE.L    (A2),(A0)
        BRA.S     SCSIMgr.nop
        ; scLoop: count down and go back (parameter 1 is the distance). This has 2 errors. Apple's
        ; 1994 source does not have them (SCSIMgrOld.a:571-578). When the count comes to 0, the code
        ; does not continue with the next instruction. It stops, and returns no error. Thus all
        ; instructions after a completed loop, also more data blocks, have no effect. And a count of
        ; 0 at the start causes 2^32 cycles of the loop.
SCSIMgr.loop:
        SUBQ.L    #1,D2
        BEQ.S     SCSIMgr.stop                  ; completed: stop
        MOVE.L    D2,scParam2(A1)               ; the TIB of the caller changes
        ADDA.L    A2,A1                         ; to the first instruction of the loop
        BRA.S     SCSIMgr.next
SCSIMgr.stop:
        MOVEQ     #0,D0                         ; scStop
        BRA.S     SCSIMgr.tibDone
        ; scComp: compare the data with the memory. This has an error: the code does not set D4
        ; back. Thus all transfers after a scComp in the same TIB also compare, and they do not
        ; store data. The 1994 source clears the flag (SCSIMgrOld.a:523).
SCSIMgr.comp:
        MOVE.B    #1,D4
        BRA.S     SCSIMgr.inc
SCSIMgr.nop:
        ADDA.W    #scSize,A1                    ; the next instruction
        BRA.S     SCSIMgr.next
        ; The end of the TIB, or an error. D0 = result.
SCSIMgr.tibDone:
        MOVE.B    D7,sMR+1(A3)                  ; DMA mode off
        MOVE.B    D7,sICR+1(A3)                 ; release the data signals
        MOVE.W    D0,srwResult(A6)
        MOVEQ     #4,D0                         ; 4 argument bytes
        BRA.W     SCSIExit
DoSCSIComplete:
        ; FUNCTION SCSIComplete (VAR stat, message: INTEGER; wait: LONGINT): OSErr. Ends an
        ; operation: it gets the status byte and the message byte from the device. If the device is
        ; in a different phase, the routine removes or sends bytes until the status comes. Then the
        ; result is scComplPhaseErr.
        MOVE.W    D7,-(SP)                      ; (SP) = result: no error
        MOVE.B    D7,sMR+1(A3)                  ; DMA mode off
        MOVE.L    Ticks,D4
        ADD.L     scoWait(A6),D4                ; D4 = the time limit, in ticks
SCSIMgr.getStat:
        MOVEQ     #0,D2
        BSR.W     SCSIGetStatus
        BEQ.S     SCSIMgr.haveStat
        CMPI.B    #scPhaseErr,D0
        BNE.S     SCSIMgr.error                 ; scCommErr: no REQ, or REQ stays on
        BSR.W     SCSICyclePhase                ; the device is in a different phase
        BEQ.S     SCSIMgr.error
        MOVE.W    D0,(SP)                       ; keep this error, also if the status comes after this
SCSIMgr.error:
        CMP.L     Ticks,D4
        BHI.S     SCSIMgr.getStat               ; try again
        MOVE.W    D0,(SP)                       ; no more time: the last error is the result
        BRA.S     SCSIMgr.complDone
SCSIMgr.haveStat:
        MOVEA.L   scoStat(A6),A1                ; address for the status
        MOVE.W    D2,(A1)
        ; If the message does not come, the code starts again with the status, although it has the
        ; status.
        BSR.W     SCSIGetMessage
        BEQ.S     SCSIMgr.haveMsg
        MOVE.W    D0,(SP)
        BRA.S     SCSIMgr.error
SCSIMgr.haveMsg:
        MOVEA.L   scoMessage(A6),A1             ; address for the message
        MOVE.W    D2,(A1)
SCSIMgr.complDone:
        MOVE.W    (SP)+,scoResult(A6)
        MOVE.B    D7,G_State(A4)                ; release the bus
        MOVE.L    Ticks,scgLastTime(A4)
        MOVEQ     #12,D0                        ; 12 argument bytes
        BRA.S     SCSIExit
DoSCSIMsgIn:
        ; FUNCTION SCSIMsgIn (VAR message: INTEGER): OSErr.
        BSR.W     SCSIGetMessage
        BNE.S     SCSIMgr.msgDone
        MOVEA.L   smiMessage(A6),A1             ; address for the message
        MOVE.W    D2,(A1)
SCSIMgr.msgDone:
        MOVE.W    D0,smiResult(A6)
        MOVEQ     #4,D0                         ; 4 argument bytes
        BRA.S     SCSIExit
DoSCSIMsgOut:
        ; FUNCTION SCSIMsgOut (message: INTEGER): OSErr.
        MOVE.W    smoMessage(A6),D2
        BSR.W     SCSISendMessage
        MOVE.W    D0,smoResult(A6)
        MOVEQ     #2,D0                         ; 2 argument bytes
        BRA.S     SCSIExit

;---------------------------------------------------------------------------------------------------
; SCSIEntry                                                                                 $01A402
;
; Makes the frame for the routines of the SCSI Manager and loads their registers. It removes its
; return address first. Thus the frame and the registers can stay on the stack when it returns.
;
; In:    (SP).L  return address of SCSIEntry, 4(SP).L  return address of the program
; Out:   A3.L  address of the SCSI chip
;        A4.L  the global variables
;        A6.L  the frame: 8 bytes below it, and the last argument of the program at 8(A6)
;        D4.L, D7.L  0. D7 stays 0 in all of the SCSI Manager
; Uses:  D4, D7, A0, A3, A4, A6
; Name:  ours
;---------------------------------------------------------------------------------------------------
SCSIEntry:
        MOVEA.L   (SP)+,A0
        LINK.W    A6,#-scSavedVct
        MOVEM.L   D2-D7/A2-A4,-(SP)
        MOVEA.L   SCSIBase,A3
        MOVEA.L   SCSIGlobals,A4
        MOVEQ     #0,D7
        MOVEQ     #0,D4
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SCSIExit                                                                                  $01A41A
;
; The end of all routines of the SCSI Manager. It removes the frame and the arguments, and returns
; to the program.
;
; In:    D0.W  number of argument bytes
; Out:   does not return here
; Uses:  D2-D7, A0, A2-A4, A6. All but A0 get the values that SCSIEntry saved
; Name:  ours (Apple: SCSIStdExit, SCSIMgrOld.a:696)
; Apple: OS/SCSIMgr/SCSIMgrOld.a:696-701
;---------------------------------------------------------------------------------------------------
SCSIExit:
        MOVEM.L   (SP)+,D2-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0                      ; return address
        ADDA.W    D0,SP                         ; only the result stays on the stack
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SCSIArbitrate                                                                             $01A426
;
; Gets the SCSI bus from the other devices. The chip puts the ID of this Macintosh on the data bus,
; and then the device with the highest ID gets the bus. If a different device gets it, the routine
; tries again, without a time limit.
;
; In:    A3.L  SCSI chip
;        A4.L  global variables
; Out:   D0.L  0, or scArbNBErr if the chip cannot start in 100 ms. Z flag agrees
; Uses:  D0-D2, D5, A0
; Name:  ours (Apple: Arbitrate, SCSIMgrOld.a:712)
; Apple: OS/SCSIMgr/SCSIMgrOld.a:712-744
;---------------------------------------------------------------------------------------------------
SCSIArbitrate:
        LEA       sICR(A3),A0
        MOVE.B    G_ID(A4),sODR+1(A3)           ; a write address of the chip is the read address plus 1
SCSIArbitrate.again:
        MOVEQ     #0,D1
        MOVE.W    TimeSCCDB,D1
        MULU.W    #100,D1
        MOVE.L    D1,D5
        SWAP      D5
        MOVE.B    D7,sMR+1(A3)                  ; stop the try before
        NOP
        MOVE.B    #iARB,sMR+1(A3)
SCSIArbitrate.wait:
        BTST      #bAIP,(A0)                    ; did the arbitration start?
        DBNE      D1,SCSIArbitrate.wait
        DBNE      D5,SCSIArbitrate.wait
        BNE.S     SCSIArbitrate.runs            ; yes
        MOVE.B    D7,sMR+1(A3)
        MOVEQ     #scArbNBErr,D0
        RTS
SCSIArbitrate.runs:
        BSR.W     SCSIBusDelay                  ; wait until the signals are stable
        BTST      #bLA,(A0)                     ; a different device got the bus
        BNE.S     SCSIArbitrate.again
        MOVEQ     #0,D0
        MOVEQ     #0,D2
        MOVE.B    sCDR(A3),D0                   ; all IDs
        MOVE.B    G_ID(A4),D2
        EOR.B     D2,D0                         ; without the ID of this Macintosh
        CMP.W     D0,D2
        BCS.S     SCSIArbitrate.again           ; there is a higher ID
        BTST      #bLA,(A0)                     ; look again
        BNE.S     SCSIArbitrate.again
        MOVEQ     #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; SCSISelectDev                                                                             $01A484
;
; Selects a device on the SCSI bus and waits until it sets BSY.
;
; In:    D0.L  SCSI ID of the device. Bit 31 = 1: set the ATN signal
;        D6.W  time limit in ms
;        A3.L  SCSI chip
;        A4.L  global variables
; Out:   D0.L  0, or scCommErr if the device does not set BSY. Z flag agrees
; Uses:  D0-D5, A0
; Name:  ours (Apple: Select, SCSIMgrOld.a:754)
; Apple: OS/SCSIMgr/SCSIMgrOld.a:754-791
;---------------------------------------------------------------------------------------------------
SCSISelectDev:
        LEA       sICR+1(A3),A0
        MOVEQ     #1,D1
        LSL.B     D0,D1                         ; D1 = bit of the device
        MOVE.L    D0,D3                         ; keep bit 31
        MOVE.B    #iSEL,(A0)
        BSR.W     SCSIBusDelay
        MOVE.B    G_ID(A4),D2
        MOVE.B    D7,sTCR+1(A3)                 ; I/O = 0: this Macintosh controls the bus
        OR.B      D2,D1                         ; the bits of the 2 IDs
        MOVE.B    D1,sODR+1(A3)
        MOVE.B    #iBSY+iSEL+iDB,D4
        TST.L     D3
        BPL.S     SCSISelectDev.signals         ; without ATN
        ORI.B     #iATN,D4
SCSISelectDev.signals:
        MOVE.B    D4,(A0)                       ; SEL, BSY and the IDs
        MOVE.B    D7,sMR+1(A3)                  ; the arbitration is complete
        MOVE.B    D7,sSER+1(A3)                 ; no interrupt if a device selects this Macintosh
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
; SCSISendCmd                                                                               $01A4E0
;
; Sends the bytes of a command block. The code makes the ACK signal for each byte.
;
; Each wait has a limit of 16 ms, also the wait for the first REQ. This is too short for some disk
; drives. The patch PA081 changes the limit to 256 ms (PatchSEROM.a:1225-1302).
;
; In:    A2.L  the bytes
;        D2.W  number of bytes, not 0
;        A3.L  SCSI chip
; Out:   D0.L  0, scCommErr (no REQ), or scPhaseErr (the device does not want a command). Z flag
;        agrees
; Uses:  D0-D2, D5, A2
; Name:  ours (Apple: SendCMD, SCSIMgrOld.a:800)
; Apple: OS/SCSIMgr/SCSIMgrOld.a:800-845
;---------------------------------------------------------------------------------------------------
SCSISendCmd:
        MOVE.B    #iCD,sTCR+1(A3)               ; the command phase
        BSR.W     SCSIWaitReq
        BNE.S     SCSISendCmd.exit
        BSR.W     SCSICheckPhase
        BNE.S     SCSISendCmd.exit
        SUBQ.L    #1,D2
SCSISendCmd.byte:
        MOVE.B    (A2)+,sODR+1(A3)
        MOVE.B    #iDB,sICR+1(A3)               ; send the byte
        BSR.W     SCSIWaitReq                   ; the device wants it
        BNE.S     SCSISendCmd.exit
        MOVE.B    #iACK+iDB,sICR+1(A3)
        BSR.W     SCSIWaitNoReq                 ; the device has the byte
        BNE.S     SCSISendCmd.exit
        MOVE.B    D7,sICR+1(A3)                 ; ACK off
        DBF       D2,SCSISendCmd.byte
        MOVEQ     #0,D0
SCSISendCmd.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; SCSITransfer                                                                              $01A51C
;
; Moves the data of one TIB instruction, with the DMA mode of the chip. The processor moves each
; byte. The device sets REQ, and the chip answers with ACK.
;
; Polled: the code looks at the DMA request bit before each byte. Blind: the code does not look.
;         Then the hardware of the SE holds the processor until the chip has the next byte. If the
;         byte does not come, the hardware gives a bus error. Thus the routine puts SCSIBusErr in
;         the vector during the transfer.
;
; In:    D2.L  number of bytes
;        A2.L  address in memory
;        D3.L  6 = bDMAR
;        D4.W  low byte $FF = write, 0 = read, 1 = compare. Bit 15 = blind
;        A3.L  SCSI chip
; Out:   D0.W  0, or scPhaseErr, scCompareErr, scBusTOErr, scCommErr. Z flag agrees
;        D2.L  number of bytes, as before
; Uses:  D0, D1, D5, D6, A0, A2
; Name:  ours
; Doc:   Inside Macintosh: Devices, Using the SCSI Manager (polled and blind transfers)
;---------------------------------------------------------------------------------------------------
SCSITransfer:
        MOVE.L    D2,D0
        BEQ.W     SCSITransfer.return           ; no bytes: no error
        MOVEM.L   D2/A1,-(SP)
        MOVE.L    SP,-scSavedSP(A6)             ; for the bus error routine
        MOVE.L    BusErrVct,-scSavedVct(A6)
        LEA       SCSIBusErr(PC),A0
        MOVE.L    A0,BusErrVct
        TST.B     D4
        BPL.S     SCSITransfer.waitByte         ; read or compare
        ; Write: wait for REQ, then start the DMA mode. This loop and the next ones have no time
        ;        limit: a device that stops here stops the Macintosh.
SCSITransfer.waitReq:
        BTST      #bREQ,sCSR(A3)
        BEQ.S     SCSITransfer.waitReq
        BSR.W     SCSIStartDMA
        BRA.S     SCSITransfer.phase
        ; Read: the DMA mode is on. Wait for a byte, or for a REQ. After a REQ, test the phase.
SCSITransfer.waitByte:
        BTST      D3,sBSR(A3)
        BNE.S     SCSITransfer.start            ; the first byte is there
        BTST      #bREQ,sCSR(A3)
        BEQ.S     SCSITransfer.waitByte
SCSITransfer.phase:
        BTST      #bPM,sBSR(A3)
        BNE.S     SCSITransfer.start            ; the correct phase
        MOVEQ     #scPhaseErr,D0
        BRA.W     SCSITransfer.exit
        ; D2 and D5 = low and high word of the number of bytes, for 2 DBF instructions. Select one
        ; of 6 loops.
SCSITransfer.start:
        MOVEQ     #0,D0
        MOVE.L    D2,D5
        SWAP      D5
        TST.W     D4
        BMI.S     SCSITransfer.blind            ; blind
        TST.B     D4
        BPL.S     SCSITransfer.polledIn         ; polled read or compare
        LEA       sODR+dACKRd+1(A3),A1          ; the write address for DMA data
        BRA.S     SCSITransfer.wrNext
SCSITransfer.polledIn:
        LEA       sIDR+dACKRd(A3),A0            ; the read address for DMA data
        BEQ.S     SCSITransfer.rdNext           ; the flags are from the TST.B: 0 = read
        BRA.S     SCSITransfer.cmpNext
        ; Polled compare. It reads all bytes, also after a difference.
SCSITransfer.cmpByte:
        BTST      D3,sBSR(A3)
        BEQ.S     SCSITransfer.cmpPhase         ; no byte
        MOVE.B    (A0),D1
        CMP.B     (A2)+,D1
        BEQ.S     SCSITransfer.cmpNext
        MOVEQ     #scCompareErr,D0
SCSITransfer.cmpNext:
        DBF       D2,SCSITransfer.cmpByte
        DBF       D5,SCSITransfer.cmpByte
        BRA.W     SCSITransfer.exit
SCSITransfer.cmpPhase:
        BTST      #bPM,sBSR(A3)
        BNE.S     SCSITransfer.cmpByte          ; the phase is correct: wait
        BRA.S     SCSITransfer.rdError
        ; Polled read.
SCSITransfer.rdByte:
        BTST      D3,sBSR(A3)
        BEQ.S     SCSITransfer.rdPhase
        MOVE.B    (A0),(A2)+
SCSITransfer.rdNext:
        DBF       D2,SCSITransfer.rdByte
        DBF       D5,SCSITransfer.rdByte
        BRA.S     SCSITransfer.exit
SCSITransfer.rdPhase:
        BTST      #bPM,sBSR(A3)
        BNE.S     SCSITransfer.rdByte           ; the phase is correct: wait
SCSITransfer.rdError:
        MOVEQ     #scPhaseErr,D0                ; the device has no more data
        BRA.S     SCSITransfer.exit
        ; Polled write.
SCSITransfer.wrByte:
        BTST      D3,sBSR(A3)
        BEQ.S     SCSITransfer.wrPhase
        MOVE.B    (A2)+,(A1)
SCSITransfer.wrNext:
        DBF       D2,SCSITransfer.wrByte
        DBF       D5,SCSITransfer.wrByte
        BRA.S     SCSITransfer.wrEnd
SCSITransfer.wrPhase:
        BTST      #bPM,sBSR(A3)
        BNE.S     SCSITransfer.wrByte
        MOVEQ     #scPhaseErr,D0
        BRA.S     SCSIEndWrite
        ; Blind transfers. The code waits for the first byte, but not for the bytes after it.
SCSITransfer.blind:
        LEA       sIDR+dACKRd(A3),A0
        LEA       sODR+dACKRd+1(A3),A1
SCSITransfer.firstByte:
        BTST      D3,sBSR(A3)
        BEQ.S     SCSITransfer.firstByte
        TST.B     D4
        BEQ.S     SCSITransfer.blindRead
        BMI.S     SCSITransfer.blindWrite
        BSR.S     SCSICompare
        BRA.S     SCSITransfer.exit
SCSITransfer.blindRead:
        BSR.S     SCSIReadFast
        BRA.S     SCSITransfer.exit
SCSITransfer.blindWrite:
        BSR.W     SCSIWriteFast
        ; The end of a write operation. The last byte is in the chip, but possibly the device does
        ; not have it. Wait until the chip wants one more byte, or until the phase changes. The
        ; limit is only 2.5 ms. After this time the result is scCommErr. The 1994 source has no
        ; limit here (SCSIMgrHW.a:762-767). The patch for SCSIWBlind also has none
        ; (PatchSEROM.a:1712-1724).
SCSITransfer.wrEnd:
        MOVE.W    TimeSCCDB,D1
SCSITransfer.lastByte:
        BTST      D3,sBSR(A3)
        BNE.S     SCSIEndWrite
        BTST      #bPM,sBSR(A3)
        BEQ.S     SCSIEndWrite
        DBF       D1,SCSITransfer.lastByte
        MOVEQ     #scCommErr,D0
SCSIEndWrite:
        ; Each write instruction of the TIB ends the DMA mode here, and the next one starts it again.
        ; Thus an interrupt can make the time between 2 blocks long. This shows an error in Quantum
        ; disks of version 7.9: after 482 microseconds, the last byte of the block is not correct.
        ; The patch for SCSIWBlind keeps the DMA mode on for the full TIB. It sends the first byte
        ; of the next block before it waits (PatchSEROM.a:1434-1730).
        MOVE.B    D7,sMR+1(A3)                  ; DMA mode off
        MOVE.B    D7,sICR+1(A3)                 ; release the data signals
SCSITransfer.exit:
        MOVE.L    -scSavedVct(A6),BusErrVct
        MOVEM.L   (SP)+,D2/A1
        TST.W     D0
SCSITransfer.return:
        RTS

;---------------------------------------------------------------------------------------------------
; SCSIBusErr                                                                                $01A630
;
; The bus error routine during a data transfer. A bus error here tells that the device did not send
; or get a byte in time. The routine does not continue the instruction that caused it. It sets the
; stack back to its condition in SCSITransfer, and that routine returns with an error.
;
; There is no test of the address. An address without a device gives no bus error. An access to the
; data of the SCSI chip can wait and then cause one, in the SE after 265 ms. The only other access
; that can do this is to an expansion card of an SE. The Classic has no slot for a card.
; A bus error from a card in an interrupt routine during the transfer also comes here. Then the
; interrupt routine does not end, and the interrupt level stays high after the return to the
; program. The patch for SCSIWBlind compares the address with that of the chip. It gives all other
; bus errors to the handler of the system (PatchSEROM.a:1751-1787).
;
; In:    (SP)  the exception frame of the bus error
;        A3.L  SCSI chip
;        A6.L  frame of the SCSI Manager
; Out:   D0.L  scBusTOErr, or scPhaseErr if the device is in a different phase
; Uses:  D0, D2, A1. D2 and A1 get the values that SCSITransfer saved
; Name:  ours
; Doc:   Guide to the Macintosh Family Hardware, second edition, page 126
;---------------------------------------------------------------------------------------------------
SCSIBusErr:
        MOVEA.L   -scSavedSP(A6),SP             ; remove the data of the exception
        MOVEQ     #scBusTOErr,D0
        BTST      #bPM,sBSR(A3)
        BNE.S     SCSIEndWrite                  ; the device is too slow
        MOVEQ     #scPhaseErr,D0                ; the device changed the phase
        BRA.S     SCSIEndWrite                  ; into SCSITransfer
SCSICmpLoop:
        ; The loop of SCSICompare. SCSICompare below starts it at its count instruction.
        MOVE.B    (A0),D1                       ; the next byte from the chip
        CMP.B     (A2)+,D1
        BEQ.S     SCSICompare
        MOVEQ     #scCompareErr,D0

;---------------------------------------------------------------------------------------------------
; SCSICompare                                                                               $01A64A
;
; Compares bytes from the device with bytes in memory, blind. It reads all bytes, also after a
; difference.
;
; In:    A0.L  read address for DMA data
;        A2.L  address in memory
;        D2.W, D5.W  low and high word of the number of bytes
;        D0.L  0
; Out:   D0.L  0, or scCompareErr
; Uses:  D0-D2, D5, A2
; Name:  ours
;
;---------------------------------------------------------------------------------------------------
SCSICompare:
        DBF       D2,SCSICmpLoop
        DBF       D5,SCSICmpLoop
        RTS

;---------------------------------------------------------------------------------------------------
; SCSIReadFast                                                                              $01A654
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
; Out:   none
; Uses:  D1, D2, D5, D6, A2
; Name:  ours
;---------------------------------------------------------------------------------------------------
SCSIReadFast:
        ; MOVE.L must have an even address. If A2 is odd, move one byte first.
        MOVE.L    A2,D5
        BTST      D7,D5                         ; D7 = 0: is bit 0 set?
        BEQ.S     SCSIReadFast.even
        MOVE.B    (A0),(A2)+
        SUBQ.L    #1,D2
SCSIReadFast.even:
        MOVE.L    D2,D1                         ; D1 = number of 64-byte blocks
        LSR.L     D3,D1
        BEQ.S     SCSIReadFast.rest             ; less than 64 bytes
        SUBQ.L    #1,D1
        MOVEQ     #64-1,D5
        AND.L     D5,D2                         ; D2 = number of bytes after the blocks
        MOVE.L    D1,D6
        SWAP      D6                            ; D6 = high word of the number of blocks
SCSIReadFast.block:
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
        DBF       D1,SCSIReadFast.block
        DBF       D6,SCSIReadFast.block
        BRA.S     SCSIReadFast.rest
SCSIReadFast.byte:
        MOVE.B    (A0),(A2)+
SCSIReadFast.rest:
        DBF       D2,SCSIReadFast.byte          ; the bytes after the blocks
        RTS

;---------------------------------------------------------------------------------------------------
; SCSIWriteFast                                                                             $01A6E0
;
; Writes bytes from memory to the device, blind, in blocks of 64 bytes. It is the same as
; SCSIReadFast in the other direction.
;
; In:    A1.L  write address for DMA data
;        A2.L  address in memory
;        D2.L  number of bytes, not 0
;        D3.L  6: a shift by 6 bits divides by 64
;        D7.L  0: bit number 0
; Out:   none
; Uses:  D1, D2, D5, D6, A2
; Name:  ours
;---------------------------------------------------------------------------------------------------
SCSIWriteFast:
        MOVE.L    A2,D5
        BTST      D7,D5                         ; an odd address?
        BEQ.S     SCSIWriteFast.even
        MOVE.B    (A2)+,(A1)                    ; yes: one byte first
        SUBQ.L    #1,D2
SCSIWriteFast.even:
        MOVE.L    D2,D1                         ; D1 = number of 64-byte blocks
        LSR.L     D3,D1
        BEQ.S     SCSIWriteFast.rest            ; less than 64 bytes
        SUBQ.L    #1,D1
        MOVEQ     #64-1,D5
        AND.L     D5,D2                         ; D2 = number of bytes after the blocks
        MOVE.L    D1,D6
        SWAP      D6                            ; D6 = high word of the number of blocks
SCSIWriteFast.block:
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
        DBF       D1,SCSIWriteFast.block
        DBF       D6,SCSIWriteFast.block
        BRA.S     SCSIWriteFast.rest
SCSIWriteFast.byte:
        MOVE.B    (A2)+,(A1)
SCSIWriteFast.rest:
        DBF       D2,SCSIWriteFast.byte         ; the bytes after the blocks
        RTS

;---------------------------------------------------------------------------------------------------
; SCSIStartDMA                                                                              $01A76C
;
; Starts the DMA mode of the chip, for the data phase.
;
; In:    D4.B  negative = write, if not: read
;        A3.L  SCSI chip
; Out:   none
; Uses:  D0
; Name:  ours
;---------------------------------------------------------------------------------------------------
SCSIStartDMA:
        MOVEQ     #iIO,D0                       ; phase: data from the device
        TST.B     D4
        BPL.S     SCSIStartDMA.phase
        MOVEQ     #0,D0                         ; phase: data to the device
SCSIStartDMA.phase:
        MOVE.B    D0,sTCR+1(A3)
        MOVE.B    #iDMA,sMR+1(A3)
        TST.B     D4
        BMI.S     SCSIStartDMA.write
        MOVE.B    D7,sIDMArx+1(A3)              ; any value starts the DMA to this Macintosh
        RTS
SCSIStartDMA.write:
        MOVE.B    #iDB,sICR+1(A3)               ; the chip puts data on the bus
        MOVE.B    D7,sDMAtx+1(A3)               ; any value starts the DMA to the device
        RTS

;---------------------------------------------------------------------------------------------------
; SCSIGetStatus                                                                             $01A794
;
; Gets the status byte from the device.
;
; In:    A3.L  SCSI chip
; Out:   D2.B  status. The other bits of D2 do not change
;        D0.L  0, scCommErr or scPhaseErr. Z flag agrees
; Uses:  D0-D2, D5
; Name:  ours (Apple: GetStat, SCSIMgrOld.a:854)
; Apple: OS/SCSIMgr/SCSIMgrOld.a:854-869
;---------------------------------------------------------------------------------------------------
SCSIGetStatus:
        MOVE.B    #iCD+iIO,sTCR+1(A3)           ; the status phase
        BSR.W     SCSIWaitReq
        BNE.S     SCSIGetStatus.exit
        BSR.W     SCSICheckPhase
        BNE.S     SCSIGetStatus.exit
        MOVE.B    sCDR(A3),D2                   ; the byte
        MOVE.B    #iACK,sICR+1(A3)
        BSR.W     SCSIWaitNoReq                 ; the device sees the ACK
        BNE.S     SCSIGetStatus.exit
        MOVE.B    D7,sICR+1(A3)
        MOVEQ     #0,D0
SCSIGetStatus.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; SCSIGetMessage                                                                            $01A7BC
;
; Gets a message byte from the device.
;
; In:    A3.L  SCSI chip
; Out:   D2.L  message
;        D0.L  0, scCommErr or scPhaseErr. Z flag agrees
; Uses:  D0-D2, D5
; Name:  ours (Apple: GetMsg, SCSIMgrOld.a:876)
; Apple: OS/SCSIMgr/SCSIMgrOld.a:876-898
;---------------------------------------------------------------------------------------------------
SCSIGetMessage:
        MOVE.B    #iMSG+iCD+iIO,sTCR+1(A3)      ; the message phase, from the device
        BSR.W     SCSIWaitReq
        BNE.S     SCSIGetMessage.exit
        BSR.W     SCSICheckPhase
        BNE.S     SCSIGetMessage.exit
        MOVEQ     #0,D2
        MOVE.B    sCDR(A3),D2                   ; the byte
        MOVE.B    #iACK,sICR+1(A3)
        BSR.W     SCSIWaitNoReq
        BNE.S     SCSIGetMessage.exit
        MOVE.B    D7,sICR+1(A3)
        MOVEQ     #0,D0
SCSIGetMessage.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; SCSISendMessage                                                                           $01A7E6
;
; Sends a message byte to the device.
;
; In:    D2.B  message
;        A3.L  SCSI chip
; Out:   D0.L  0, scCommErr or scPhaseErr. Z flag agrees
; Uses:  D0, D1, D5
; Name:  ours (Apple: SendMsg, SCSIMgrOld.a:904)
; Apple: OS/SCSIMgr/SCSIMgrOld.a:904-921
;---------------------------------------------------------------------------------------------------
SCSISendMessage:
        MOVE.B    #iMSG+iCD,sTCR+1(A3)          ; the message phase, to the device
        BSR.W     SCSIWaitReq
        BNE.S     SCSISendMessage.exit
        BSR.W     SCSICheckPhase
        BNE.S     SCSISendMessage.exit
        MOVE.B    #iDB,sICR+1(A3)               ; this also sets ATN off
        MOVE.B    D2,sODR+1(A3)
        MOVE.B    #iACK+iDB,sICR+1(A3)
        BSR.W     SCSIWaitNoReq
        BNE.S     SCSISendMessage.exit
        MOVE.B    D7,sICR+1(A3)
        MOVEQ     #0,D0
SCSISendMessage.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; SCSIBusDelay                                                                              $01A816
;
; Waits until the signals of the bus are stable. The loop has 49 passes. The time thus changes with
; the speed of the processor.
;
; In:    none
; Out:   none
; Uses:  D0
; Name:  ours (Apple: busdelay, SCSIMgrOld.a:931)
; Apple: OS/SCSIMgr/SCSIMgrOld.a:931-936 (the later source uses TimeDBRA)
;---------------------------------------------------------------------------------------------------
SCSIBusDelay:
        MOVEQ     #$30,D0
SCSIBusDelay.wait:
        DBF       D0,SCSIBusDelay.wait
        RTS

;---------------------------------------------------------------------------------------------------
; SCSIBusReset                                                                              $01A81E
;
; Resets the SCSI bus, and waits 275 ms until the devices are ready again.
;
; In:    D7.L  0
;        A3.L  SCSI chip
; Out:   none
; Uses:  D0, D5
; Name:  ours
;---------------------------------------------------------------------------------------------------
SCSIBusReset:
        MOVE.W    TimeDBRA,D0
        LSR.W     #3,D0                         ; 1/8 ms
        MOVE.W    SR,-(SP)
        ORI.W     #$300,SR                      ; no interrupts while the reset signal is on
        MOVE.B    #iRST,sICR+1(A3)
SCSIBusReset.signal:
        DBF       D0,SCSIBusReset.signal
        MOVE.B    D7,sICR+1(A3)
        TST.B     sRESET(A3)                    ; a read operation here clears the interrupt that the reset makes
        MOVE.W    (SP)+,SR
        MOVE.W    TimeDBRA,D0
        MULU.W    #275,D0
        MOVE.L    D0,D5
        SWAP      D5
SCSIBusReset.ready:
        DBF       D0,SCSIBusReset.ready
        DBF       D5,SCSIBusReset.ready
        MOVE.B    D7,sMR+1(A3)
        RTS

;---------------------------------------------------------------------------------------------------
; wfbsy                                                                                     $01A858
;
; Waits until a device sets the BSY signal.
;
; In:    D1.W  time limit in ms
;        A3.L  SCSI chip
; Out:   D0.L  0, or scCommErr if the time is over. Z flag agrees
; Uses:  D0, D1, D5
; Apple: OS/SCSIMgr/SCSIMgrOld.a:943-956
;---------------------------------------------------------------------------------------------------
wfbsy:
        MULU.W    TimeSCCDB,D1                  ; number of passes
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
; SCSIWaitNotBusy                                                                           $01A878
;
; Waits until no device sets the BSY signal. It is a copy of wfbsy with the opposite test. No code
; of this ROM calls it.
;
; In:    D1.W  time limit in ms
;        A3.L  SCSI chip
; Out:   D0.L  0, or scCommErr if the time is over. Z flag agrees
; Uses:  D0, D1, D5
; Name:  ours
;---------------------------------------------------------------------------------------------------
SCSIWaitNotBusy:
        MULU.W    TimeSCCDB,D1
        MOVE.L    D1,D5
        SWAP      D5
        MOVEQ     #0,D0
SCSIWaitNotBusy.wait:
        BTST      #bBSY,sCSR(A3)
        DBEQ      D1,SCSIWaitNotBusy.wait
        DBEQ      D5,SCSIWaitNotBusy.wait
        BEQ.S     SCSIWaitNotBusy.exit
        MOVEQ     #scCommErr,D0
SCSIWaitNotBusy.exit:
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; SCSIWaitNoReq                                                                             $01A898
;
; Waits until the device sets its REQ signal off. This shows that it has the byte.
;
; In:    A3.L  SCSI chip
; Out:   D0.L  0, or scCommErr after approximately 16 ms. Z flag agrees
; Uses:  D0, D1, D5
; Name:  ours (Apple: wfnREQ, SCSIMgrOld.a:964)
; Apple: OS/SCSIMgr/SCSIMgrOld.a:964-979 (the time limit is 256 ms there)
;---------------------------------------------------------------------------------------------------
SCSIWaitNoReq:
        MOVEQ     #0,D1
        MOVE.W    TimeSCCDB,D1
        LSL.L     #4,D1                         ; 16 ms
        MOVE.L    D1,D5
        SWAP      D5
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
; SCSIWaitReq                                                                               $01A8BC
;
; Waits until the device sets its REQ signal. This shows that it wants to send or get a byte.
;
; The time limit is short. Apple changed it to 256 ms in later versions, because some devices are
; slower.
;
; In:    A3.L  SCSI chip
; Out:   D0.L  0, or scCommErr after approximately 16 ms. Z flag agrees
; Uses:  D0, D1, D5
; Name:  ours (Apple: wfREQ, SCSIMgrOld.a:987)
; Apple: OS/SCSIMgr/SCSIMgrOld.a:987-1002, history at line 105
;---------------------------------------------------------------------------------------------------
SCSIWaitReq:
        MOVEQ     #0,D1
        MOVE.W    TimeSCCDB,D1
        LSL.L     #4,D1                         ; 16 ms
        MOVE.L    D1,D5
        SWAP      D5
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
; SCSICyclePhase                                                                            $01A8E0
;
; Brings a device into the phase that the program wants. While the device is in a different phase,
; the routine does what the device wants: it reads bytes and does not keep them, or it sends bytes
; with the value $EE. SCSIComplete uses this to come to the status phase after an incomplete
; transfer.
;
; In:    A3.L  SCSI chip, with the phase that the program wants in sTCR
;        D7.L  0
; Out:   D0.W  0 = the phase was already correct, scComplPhaseErr = the routine moved bytes,
;        scCommErr = no REQ. Z flag agrees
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
        MOVE.B    D2,sTCR+1(A3)
        BTST      #bIO,sCSR(A3)
        BEQ.S     SCSICyclePhase.send           ; the device wants a byte
        MOVE.B    sCDR(A3),D2                   ; read a byte, and ignore it
        MOVE.B    #iACK,sICR+1(A3)
        BRA.S     SCSICyclePhase.ack
SCSICyclePhase.send:
        MOVE.B    #iDB,sICR+1(A3)
        MOVE.B    #$EE,sODR+1(A3)               ; a byte without a meaning
        MOVE.B    #iACK+iDB,sICR+1(A3)
SCSICyclePhase.ack:
        MOVE.W    #scComplPhaseErr,(SP)
        BSR.W     SCSIWaitNoReq
        BNE.S     SCSICyclePhase.exit
        MOVE.B    D7,sICR+1(A3)
        MOVE.B    D3,sTCR+1(A3)                 ; the initial phase again
        BSR.W     SCSIBusDelay
        BTST      #bPM,sBSR(A3)
        BEQ.S     SCSICyclePhase.byte           ; not yet: the next byte
SCSICyclePhase.exit:
        MOVE.W    (SP)+,D0
        RTS

;---------------------------------------------------------------------------------------------------
; SCSICheckPhase                                                                            $01A94C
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

;---------------------------------------------------------------------------------------------------
; InsTime                                                                                   $01A95C
;
; The trap _InsTime: puts a task into the queue of the Time Manager. PrimeTime starts its time.
;
; The queue has no sequence. tmCount of each task is the time in ms until its end. The value 0 tells
; that the task does not wait. VIA timer 2 operates for the task with the shortest time. When the
; timer ends, TimeTimer2Int subtracts its time from all tasks that wait. The Time Manager of 1988
; and after is a different program (TimeMgr.a:57-60).
;
; The routine does not set tmCount to 0. If the program did not do this, the task can start without
; a call of PrimeTime. tmCount is a long. The type INTEGER in Inside Macintosh IV is an error
; (TimeMgr.a:130). A record of that type is 2 bytes short, and PrimeTime writes into the 2 bytes
; after it.
;
; In:    A0.L  task: qLink, qType, tmAddr (routine), tmCount
; Out:   D0.L  0
; Uses:  D0, A1
; Map:   INSTIME, and TIMEMGR, the name of the module
; Doc:   Inside Macintosh: Processes, Time Manager: "you should set the tmCount field to 0"
;---------------------------------------------------------------------------------------------------
InsTime:
TIMEMGR:
        MOVEA.L   TimeVars,A1
        LEA       MSQueue(A1),A1
        _Enqueue
        MOVEQ     #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; RmvTime                                                                                   $01A96A
;
; The trap _RmvTime: removes a task from the queue. The program gets no information about the time
; that the task did not use.
;
; An error: if the task is the one that the timer operates for, the routine starts the timer new for
;           the next task. But it does not subtract the time since the start of the timer. Thus all
;           other tasks end after the correct time, with a difference of 83 ms maximum. There is
;           also no result code: the value in D0 has no meaning.
;
; A second error: the interrupts stay on. If an interrupt routine calls PrimeTime while
; TimeSelectTask goes through the queue, TimeSelectTask then starts the timer for the task that it
; found before. The new task thus starts after the correct time.
;
; In:    A0.L  task
; Out:   none
; Uses:  D0, D1, A0, A1
;---------------------------------------------------------------------------------------------------
RmvTime:
        MOVEA.L   TimeVars,A1
        LEA       MSQueue(A1),A1
        _Dequeue
        MOVEA.L   TimeVars,A1
        MOVE.L    TTAppoint(A1),D0
        CMP.L     A0,D0
        BNE.S     RmvTime.exit                  ; the timer operates for a different task
        BSR.S     TimeSelectTask
RmvTime.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; PrimeTime                                                                                 $01A984
;
; The trap _PrimeTime: starts the time of a task. When the time ends, the Time Manager calls the
; routine of the task at interrupt level.
;
; In:    A0.L  task, in the queue
;        D0.L  time in ms
; Out:   none. D0 is not a result code.
; Uses:  D0, D1, A1, and what the task routines change, but not D2, A0 and A2
;---------------------------------------------------------------------------------------------------
PrimeTime:
        MOVE.W    SR,-(SP)
        MOVE.W    #$2700,SR                     ; no interrupts
        MOVE.L    D0,tmCount(A0)
        MOVE.L    A0,-(SP)                      ; keep the task
        MOVEA.L   TimeVars,A0
        MOVE.L    TTAppoint(A0),D1
        BEQ.S     PrimeTime.start               ; the timer does not operate
        ; The timer operates for a different task. If that task has a shorter time, or the same, do
        ; not change the timer. This has an error. The next interrupt subtracts the full time of the
        ; timer from the new task also, but a part of that time was before this call. Thus the new
        ; task ends before the correct time, with a difference of 83 ms maximum.
        ; If the task is the active one, the instruction above wrote the new time into its tmCount.
        ; The two values are then the same, and the routine does not change the timer. Thus a shorter
        ; time for the active task has no effect: the task ends at the end of the first time. A longer
        ; time starts at the first call, not at this one.
        MOVEA.L   D1,A1
        CMP.L     tmCount(A1),D0
        BGE.S     PrimeTime.taskOK              ; the new task has no shorter time
        ; The new task is the next one to end. Read the timer, high byte and low byte, and calculate
        ; the time since its start. Put this time into TTInt, as if the timer had that value and
        ; is at its end. Add it to the new task, because TimeTimer2Int subtracts it from that task.
        ; Then TimeTimer2Int starts the timer again.
        ; There is no test for a timer that is after 0. This occurs if the interrupts are off at the end
        ; of the time. Such a timer continues from $FFFF (TimeMgr.a:191-193), and D1 becomes 83 or less.
        ; The time since the start is then 0 or negative, and all tasks that wait end after their time.
        ; If the new tmCount becomes 0, the new task does not wait, and its routine does not start. For
        ; example, the active task has 80 ms, the timer is 1 ms after 0, and the new task has 2 ms.
        ; The PrimeTime of System 4.1, 4.3 and 6.0.8 starts this task at the correct time.
        MOVEQ     #0,D1
        MOVEA.L   VIA,A1
        MOVE.B    vT2CH(A1),D1
        ROR.W     #8,D1                         ; into bits 8 to 15
        MOVE.B    vT2C(A1),D1                   ; this read operation also clears the interrupt flag of timer 2
        DIVU.W    #tmPerMs,D1
        EXT.L     D1                            ; D1 = time in ms until the end of the timer
        SUB.L     D1,TTInt(A0)
        MOVE.L    TTInt(A0),D1                  ; D1 = time in ms since the start of the timer
        MOVEA.L   (SP)+,A0
        ADD.L     D1,tmCount(A0)
        BSR.W     TimeTimer2Int
        BRA.S     PrimeTime.exit
        ; Start the timer. If the time is 0, TimeSelectTask sees no task that waits. Then the Time
        ; Manager does not call the routine of the task.
PrimeTime.start:
        BSR.S     TimeSelectTask
PrimeTime.taskOK:
        MOVEA.L   (SP)+,A0
PrimeTime.exit:
        MOVE.W    (SP)+,SR
        RTS

;---------------------------------------------------------------------------------------------------
; TimeSelectTask                                                                            $01A9D0
;
; Disables the interrupt of the timer, finds the task with the shortest time, and starts the timer
; for it.
;
; In:    none
; Out:   TTAppoint  that task, or 0
; Uses:  D0, D1, A0, A1
; Name:  ours
;---------------------------------------------------------------------------------------------------
TimeSelectTask:
        MOVEA.L   VIA,A1
        MOVE.B    #$20,vIER(A1)                 ; disable the interrupt: bit 5 = timer 2, bit 7 = 0
        MOVE.L    D2,-(SP)
        ; D2 = the shortest time. It starts as $7FFFFFFF, the largest positive number.
        MOVEQ     #-1,D2
        BCLR      #$1F,D2
        MOVEQ     #0,D1                         ; D1 = no task
        MOVEA.L   TimeVars,A1
        MOVE.L    MSQueue+qHead(A1),D0
        BEQ.S     TimeSelectTask.store          ; empty queue
TimeSelectTask.task:
        MOVEA.L   D0,A0
        TST.L     tmCount(A0)
        BEQ.S     TimeSelectTask.next           ; this task does not wait
        CMP.L     tmCount(A0),D2
        BLT.S     TimeSelectTask.next           ; longer
        MOVE.L    tmCount(A0),D2
        MOVE.L    A0,D1                         ; the shortest time until here
TimeSelectTask.next:
        MOVE.L    qLink(A0),D0
        BNE.S     TimeSelectTask.task
TimeSelectTask.store:
        MOVE.L    D1,TTAppoint(A1)
        MOVE.L    (SP)+,D2
        BSR.S     TimeStartTimer                ; a call and a return, where the next routine starts directly after this one
        RTS

;---------------------------------------------------------------------------------------------------
; TimeStartTimer                                                                            $01AA10
;
; Loads VIA timer 2 with the time of a task. The timer has only 16 bits and counts for a maximum of
; 83 ms. A longer time uses the timer more than one time: TimeTimer2Int subtracts 83 ms, and no task
; ends.
;
; In:    D1.L  task, or 0 = do not start the timer
; Out:   TTInt  the time in ms
; Uses:  D0, D1, A0, A1
; Name:  ours
;---------------------------------------------------------------------------------------------------
TimeStartTimer:
        TST.L     D1
        BEQ.S     TimeStartTimer.exit           ; no task: the timer interrupt stays disabled
        MOVEA.L   D1,A1
        MOVE.L    tmCount(A1),D1
        MOVEQ     #tmMaxLoad,D0
        CMP.L     D0,D1
        BLE.S     TimeStartTimer.load
        MOVE.L    D0,D1
TimeStartTimer.load:
        MOVEA.L   TimeVars,A1
        MOVE.L    D1,TTInt(A1)
        MULU.W    #tmPerMs,D1                   ; D1 = timer cycles
        MOVEA.L   VIA,A1
        MOVE.B    D1,vT2C(A1)                   ; low byte
        ROR.W     #8,D1                         ; the high byte
        MOVE.B    D1,vT2CH(A1)                  ; this starts the timer
        MOVE.B    #$A0,vIER(A1)                 ; enable the interrupt: bit 7 = 1
        LEA       TimeTimer2Int(PC),A0          ; the code sets the vector at each start
        MOVE.L    A0,Lvl1DT+20                  ; the routine for interrupt 5 of the VIA, timer 2
TimeStartTimer.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; TimeTimer2Int                                                                             $01AA4A
;
; The interrupt routine of VIA timer 2. It subtracts the time of the timer from all tasks that wait,
; and starts the timer for the next task. Then it calls the routine of each task that is at its end.
; PrimeTime also calls it. In that case, the task routines operate with all interrupts disabled.
;
; The routine must not call a task while it goes through the queue, because a task can change the
; queue. Thus it puts the address of each routine on the stack, and calls them from there at the
; end. The last task in the queue is thus the first one to start.
;
; A task routine gets no pointer to its task, not in A1 and not in other registers. There is also no
; test for an address of 0. The Time Manager of 1988 has the pointer and the test
; (TimeMgr.a:145-151).
;
; In:    none
; Out:   none
; Uses:  none, and what the task routines change, but not D0-D2 and A0-A2
; Name:  ours (Apple: Timer2Int in the later source)
;---------------------------------------------------------------------------------------------------
TimeTimer2Int:
        MOVEM.L   D0-D2/A0-A2,-(SP)
        MOVE.W    SR,D2                         ; D2 = SR of the caller
        ORI.W     #$300,SR
        MOVEA.L   TimeVars,A1
        MOVE.L    MSQueue+qHead(A1),D0
        BEQ.S     TimeTimer2Int.noTasks         ; empty queue
        MOVE.L    TTInt(A1),D1                  ; D1 = the time since the start of the timer
        MOVEA.L   SP,A2                         ; A2 = the end of the list on the stack
TimeTimer2Int.task:
        MOVEA.L   D0,A0
        TST.L     tmCount(A0)
        BEQ.S     TimeTimer2Int.next            ; this task does not wait
        SUB.L     D1,tmCount(A0)
        BGT.S     TimeTimer2Int.next            ; not at its end
        CLR.L     tmCount(A0)                   ; it does not wait now
        MOVE.L    tmAddr(A0),-(SP)              ; put its routine on the list
TimeTimer2Int.next:
        MOVE.L    qLink(A0),D0
        BNE.S     TimeTimer2Int.task
        ; Start the timer first. Then the time of the task routines does not change the time of the
        ; other tasks. A task can also call PrimeTime again.
        BSR.W     TimeSelectTask
        MOVE.W    D2,SR
TimeTimer2Int.call:
        CMPA.L    A2,SP
        BEQ.S     TimeTimer2Int.exit            ; the list is empty
        MOVEA.L   (SP)+,A0
        MOVEM.L   D2/A2,-(SP)                   ; a task routine can change these registers
        JSR       (A0)
        MOVEM.L   (SP)+,D2/A2
        BRA.S     TimeTimer2Int.call
TimeTimer2Int.noTasks:
        MOVE.W    D2,SR
TimeTimer2Int.exit:
        MOVEM.L   (SP)+,D0-D2/A0-A2
        RTS
