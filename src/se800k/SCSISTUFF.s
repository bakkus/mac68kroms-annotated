; SCSISTUFF.s
; SCSI Manager (OS/SCSIMgr/SCSIMgrOld.a)
; $01A19C-$01A95C
;
; This introduction is about the 2 files SCSISTUFF.s and TIMEMGR.s.
;
; These 2 files are 2 managers that have no relation. The SCSI Manager gives commands and data to
; the devices on the SCSI bus, through the 5380 chip. It knows no disks and no blocks. The drivers
; of the disks do that, and SCSIBoots loads them. The Time Manager is in TIMEMGR.s. It calls a
; routine after a time in milliseconds. The disk driver .Sony uses it.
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
; the code writes the phase that it wants into the chip, and waits for REQ. Then CheckPhase
; compares the 2 phases. If they are different, the result is scPhaseErr. In SCSIComplete,
; CyclePhase then moves bytes without a use, until the device comes to the status phase or sets
; no REQ.
;
; DATA. The caller of SCSIRead or SCSIWrite gives a small program, the TIB. Each instruction has a
; word for the operation and 2 longs, usually the address and the number of bytes. There are 8
; operations, from scInc to scComp. DataXfer moves the data of one instruction. A polled
; transfer examines the chip before each byte. A blind transfer waits only for the first byte. After
; that, the hardware stops the processor until the chip is ready. If a byte does not come, there is
; a bus error. DataXfer puts SCSIBusErr into the vector, and this routine makes a result code.
;
; TIME MANAGER. The block at TimeVars has the queue of the tasks (MSQueue), the active task
; (TTAppoint) and the time in the timer (TTInt). The field tmCount of a task is the time in ms
; until its end. The value 0 tells that the task does not wait.
;
; All tasks use one timer, timer 2 of the VIA. TimeSelectTask finds the task with the shortest time,
; and TimeStartTimer starts the timer for it. The timer has 16 bits, thus one start is for a maximum
; of 83 ms. At its end, Timer2Int subtracts TTInt from each task that waits. It starts the
; timer again, and then calls the routines of the tasks that are at their end. To operate again, a
; task needs a new call of PrimeTime.
;
; If the time of a new task is shorter than that of the active task, the timer must start again.
; PrimeTime puts the time since the last start into TTInt, and adds it to the new task. Then it
; calls Timer2Int, as if the timer were at its end.
;
; FAULTS. NewSCSIRead, DataXfer, DoSCSIGet, SendCMD_SCSISTUFF, SCSIBusErr and DoSCSIComplete have
; faults.

;---------------------------------------------------------------------------------------------------
; InitSCSIMgr                                                                               $01A19C
;
; Starts the SCSI Manager. It makes the block of global variables in the system heap, with a table
; of 24 addresses, one for each selector. Then it gets the SCSI ID of this Macintosh from the
; parameter RAM, and resets the SCSI bus.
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
        BNE.S     InitSCSIMgr.InitSCSIDone      ; no memory: there is no SCSI Manager
        MOVE.L    A0,D0
        AND.L     Lo3Bytes,D0                   ; a clean address
        MOVEA.L   D0,A0
        MOVE.L    A0,SCSIGlobals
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
        ; Read byte 2 of the parameter RAM. Bits 0-2 are the ID, and bits 3-6 must be 1001. If not,
        ; the byte is not correct, and the ID becomes 7.
        MOVE.W    D7,-(SP)                      ; 2 bytes on the stack for the byte
        MOVEA.L   SP,A0
        MOVE.L    #$00010002,D0                 ; 1 byte, at address 2
        _ReadXPRam
        MOVE.B    (SP),D0
        ANDI.B    #$78,D0
        CMPI.B    #$48,D0
        BEQ.S     InitSCSIMgr.GotID             ; correct
        MOVE.B    #$48+scDefaultID,(SP)
        MOVEA.L   SP,A0
        MOVE.L    #$00010002,D0
        _WriteXPRam
InitSCSIMgr.GotID:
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
InitSCSIMgr.InitSCSIDone:
        RTS

;---------------------------------------------------------------------------------------------------
; SCSIMgr                                                                                   $01A206
;
; The trap _SCSIDispatch: the SCSI Manager. A word on the stack selects the routine. Programs call
; SCSIGet, SCSISelect, SCSICmd, then SCSIRead or SCSIWrite, and at the end SCSIComplete.
;
; The code from here to SCSIEntry has all the routines that a program can call. Each one starts with
; the registers from SCSIEntry. Each one puts its result, if it has one, in the frame and goes to
; SCSIStdExit with the number of argument bytes in D0.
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
        BCC.S     Unimplemented                 ; selector too large: system error
        BSR.W     SCSIEntry                     ; make the frame and load the registers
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
        DC.W      DoSCSIInstall-OffsetTbl_SCSIMgr ; 7   SCSIInstall: no operation
        DC.W      NewSCSIRead-OffsetTbl_SCSIMgr ; 8   SCSIRBlind
        DC.W      NewSCSIWrite-OffsetTbl_SCSIMgr ; 9   SCSIWBlind
        DC.W      DoSCSIStat-OffsetTbl_SCSIMgr  ; 10  SCSIStat
        DC.W      DoSCSISelect-OffsetTbl_SCSIMgr ; 11  SCSISelAtn
        DC.W      DoSCSIMsgIn-OffsetTbl_SCSIMgr ; 12  SCSIMsgIn
        DC.W      DoSCSIMsgOut-OffsetTbl_SCSIMgr ; 13  SCSIMsgOut
        DC.W      Unimplemented-OffsetTbl_SCSIMgr ; 14 to 23: no routine
        DC.W      Unimplemented-OffsetTbl_SCSIMgr
        DC.W      Unimplemented-OffsetTbl_SCSIMgr
        DC.W      Unimplemented-OffsetTbl_SCSIMgr
        DC.W      Unimplemented-OffsetTbl_SCSIMgr
        DC.W      Unimplemented-OffsetTbl_SCSIMgr
        DC.W      Unimplemented-OffsetTbl_SCSIMgr
        DC.W      Unimplemented-OffsetTbl_SCSIMgr
        DC.W      Unimplemented-OffsetTbl_SCSIMgr
        DC.W      Unimplemented-OffsetTbl_SCSIMgr
Unimplemented:
        ; A selector that has no routine: system error 12.
        MOVEQ     #dsCoreErr,D0
        _SysError
SCSIMgr.forever:
        BRA.S     SCSIMgr.forever               ; it is not safe to continue
DoSCSIInstall:
        BRA.S     SCSIMgr.NoByteExit
DoSCSIStat:
        ; FUNCTION SCSIStat: INTEGER. Gives 2 registers of the chip: the high byte is Bus and
        ; Status, the low byte is Current SCSI Bus Status.
        MOVE.B    sBSR(A3),ssaResult(A6)
        MOVE.B    sCSR(A3),ssaResult+1(A6)
        BRA.S     SCSIMgr.NoByteExit
DoSCSIReset:
        ; FUNCTION SCSIReset: OSErr. Resets the bus and all devices on it. The bus is then free for
        ; the next program.
        BSR.W     SCSIBusReset
        MOVE.W    D7,srsetResult(A6)            ; the result is always 0
        MOVE.B    D7,G_State(A4)
        MOVE.W    D7,scgWord62(A4)
SCSIMgr.NoByteExit:
        MOVEQ     #0,D0                         ; no argument bytes
        BRA.W     SCSIStdExit
DoSCSIGet:
        ; FUNCTION SCSIGet: OSErr. Gets the bus for the caller. If a different program has it, the
        ; routine waits for 100 ms. Only code at interrupt level can release the bus during this
        ; time. If an interrupt routine calls SCSIGet while a program has the bus, the wait has no
        ; use: the program cannot continue. A driver that tries again and again stops the machine.
        ; This occurred with FileShare (SCSILinkPatch.a:136-152). There is an error: the test and
        ; the MOVE.B at .free are 2 instructions. If an interrupt routine calls SCSIGet between
        ; them, the 2 callers find the bus free. The second one starts its operation. If it keeps
        ; the bus, the first one then gets scArbNBErr and clears G_State, although the bus is in
        ; use. The patch PMAB466 has one BSET for the test and the change, and it does not wait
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
        BSR.W     Arbitrate
        BEQ.S     SCSIMgr.getDone               ; no error
        MOVE.B    D7,G_State(A4)
SCSIMgr.getDone:
        MOVE.W    D0,sgtResult(A6)
        BRA.S     SCSIMgr.NoByteExit
DoSCSISelect:
        ; FUNCTION SCSISelect (targetID: INTEGER): OSErr, and SCSISelAtn. Selects a device.
        ; SCSISelAtn also sets the ATN signal, which tells the device that a message comes.
        MOVEQ     #0,D0
        CMPI.W    #scsiSelAtn,D1
        BNE.S     SCSIMgr.noATN
        BSET      #$1F,D0                       ; bit 31 = with ATN
SCSIMgr.noATN:
        MOVE.W    sslTarget(A6),D0              ; the ID
        MOVE.W    #250,D6                       ; time limit in ms
        BSR.W     Select
        BEQ.S     SCSIMgr.selDone
        MOVE.B    D7,G_State(A4)                ; no device: release the bus
SCSIMgr.selDone:
        MOVE.W    D0,sslResult(A6)
        MOVEQ     #2,D0                         ; 2 argument bytes
        BRA.W     SCSIStdExit
DoSCSICmd:
        ; FUNCTION SCSICmd (buffer: Ptr; count: INTEGER): OSErr. Sends a command block to the
        ; device.
        MOVEA.L   scdBuffer(A6),A2
        MOVE.W    scdCount(A6),D2               ; number of bytes
        BSR.W     SendCMD_SCSISTUFF
        BEQ.S     SCSIMgr.cmdDone
        MOVE.B    D7,G_State(A4)                ; error: release the bus
SCSIMgr.cmdDone:
        MOVE.W    D0,scdResult(A6)
        MOVEQ     #6,D0                         ; 6 argument bytes
        BRA.W     SCSIStdExit
NewSCSIWrite:
        ; FUNCTION SCSIRead, SCSIRBlind, SCSIWrite, SCSIWBlind (tibPtr: Ptr): OSErr. Moves data as a
        ; small program tells it. This program is the TIB: a list of instructions of 10 bytes, each
        ; with an operation code and 2 parameters.
        ; D4 gives the operation to DataXfer. Low byte: $FF = write, 0 = read, 1 = compare. Bit
        ; 15 = 1 for a transfer without a test before each byte (Apple: blind).
        ST        D4
NewSCSIRead:
        MOVEQ     #bDMAR,D3                     ; D3 is this bit number, and also the shift count for 64-byte blocks
        CMPI.W    #scsiRBlind,D1
        BLT.S     SCSIMgr.tib                   ; SCSIRead or SCSIWrite
        BSET      #$F,D4
SCSIMgr.tib:
        MOVEA.L   srwTIB(A6),A1                 ; A1 = the instruction
        TST.B     D4
        BMI.S     SCSIMgr.exec                  ; a write operation starts the DMA mode for each instruction
        BSR.W     SCSIStartDMA                  ; a read operation starts it only here
        ; The loop: get one instruction and do it.
SCSIMgr.exec:
        MOVEA.L   scParam1(A1),A2               ; A2 = parameter 1, usually the address of the data
        MOVE.W    scOpcode(A1),D0
        MOVE.L    scParam2(A1),D2               ; D2 = parameter 2, usually the number of bytes
        SUBQ.W    #1,D0
        BEQ.S     SCSIMgr.c_inc                 ; 1 = scInc
        SUBQ.W    #1,D0
        BEQ.S     SCSIMgr.c_noinc               ; 2 = scNoInc
        SUBQ.W    #1,D0
        BEQ.S     SCSIMgr.c_add                 ; 3 = scAdd
        SUBQ.W    #1,D0
        BEQ.S     SCSIMgr.c_move                ; 4 = scMove
        SUBQ.W    #1,D0
        BEQ.S     SCSIMgr.c_loop                ; 5 = scLoop
        SUBQ.W    #1,D0
        BEQ.S     SCSIMgr.next_cmd              ; 6 = scNop
        SUBQ.W    #1,D0
        BEQ.S     SCSIMgr.c_stop                ; 7 = scStop
        SUBQ.W    #1,D0
        BEQ.S     SCSIMgr.c_compare             ; 8 = scComp
        MOVEQ     #scBadparmsErr,D0             ; all other codes
        BRA.S     SCSIMgr.data_end
        ; scInc: move the data, then add the count to the address in the TIB. A loop thus gets the
        ; next block each time.
SCSIMgr.c_inc:
        BSR.W     DataXfer
        BNE.S     SCSIMgr.data_end
        ADD.L     D2,scParam1(A1)               ; the TIB of the caller changes
        BRA.S     SCSIMgr.next_cmd
SCSIMgr.c_noinc:
        BSR.W     DataXfer                      ; scNoInc: move the data, the address stays the same
        BNE.S     SCSIMgr.data_end
        BRA.S     SCSIMgr.next_cmd
SCSIMgr.c_add:
        ADD.L     D2,(A2)                       ; scAdd: add a number to a long in memory
        BRA.S     SCSIMgr.next_cmd
SCSIMgr.c_move:
        MOVEA.L   D2,A0                         ; scMove: copy a long to the address in parameter 2
        MOVE.L    (A2),(A0)
        BRA.S     SCSIMgr.next_cmd
        ; scLoop: count down and go back (parameter 1 is the distance). This has 2 errors. Apple's
        ; 1994 source does not have them (SCSIMgrOld.a:571-578). When the count comes to 0, the code
        ; does not continue with the next instruction. It stops, and returns no error. Thus all
        ; instructions after a completed loop, also more data blocks, have no effect. And a count of
        ; 0 at the start causes 2^32 cycles of the loop.
SCSIMgr.c_loop:
        SUBQ.L    #1,D2
        BEQ.S     SCSIMgr.c_stop                ; completed: stop
        MOVE.L    D2,scParam2(A1)               ; the TIB of the caller changes
        ADDA.L    A2,A1                         ; to the first instruction of the loop
        BRA.S     SCSIMgr.exec
SCSIMgr.c_stop:
        MOVEQ     #0,D0                         ; scStop
        BRA.S     SCSIMgr.data_end
        ; scComp: compare the data with the memory. This has an error: the code does not set D4
        ; back. Thus all transfers after a scComp in the same TIB also compare, and they do not
        ; store data. The 1994 source clears the flag (SCSIMgrOld.a:523).
SCSIMgr.c_compare:
        MOVE.B    #1,D4
        BRA.S     SCSIMgr.c_inc
SCSIMgr.next_cmd:
        ADDA.W    #scSize,A1                    ; the next instruction
        BRA.S     SCSIMgr.exec
        ; The end of the TIB, or an error. D0 = result.
SCSIMgr.data_end:
        MOVE.B    D7,sMR+1(A3)                  ; DMA mode off
        MOVE.B    D7,sICR+1(A3)                 ; release the data signals
        MOVE.W    D0,srwResult(A6)
        MOVEQ     #4,D0                         ; 4 argument bytes
        BRA.W     SCSIStdExit
DoSCSIComplete:
        ; FUNCTION SCSIComplete (VAR stat, message: INTEGER; wait: LONGINT): OSErr. Ends an
        ; operation: it gets the status byte and the message byte from the device. If the device is
        ; in a different phase, the routine removes or sends bytes until the status comes. Then the
        ; result is scComplPhaseErr.
        MOVE.W    D7,-(SP)                      ; (SP) = result: no error
        MOVE.B    D7,sMR+1(A3)                  ; DMA mode off
        MOVE.L    Ticks,D4
        ADD.L     scoWait(A6),D4                ; D4 = the time limit, in ticks
SCSIMgr.chkStatus:
        MOVEQ     #0,D2
        BSR.W     GetStat
        BEQ.S     SCSIMgr.gotStatus
        CMPI.B    #scPhaseErr,D0
        BNE.S     SCSIMgr.checkTime             ; scCommErr: no REQ, or REQ stays on
        BSR.W     CyclePhase                    ; the device is in a different phase
        BEQ.S     SCSIMgr.checkTime
        MOVE.W    D0,(SP)                       ; keep this error, also if the status comes after this
SCSIMgr.checkTime:
        CMP.L     Ticks,D4
        BHI.S     SCSIMgr.chkStatus             ; try again
        MOVE.W    D0,(SP)                       ; no more time: the result is D0, also if it is 0
        BRA.S     SCSIMgr.completeDone
SCSIMgr.gotStatus:
        MOVEA.L   scoStat(A6),A1                ; address for the status
        MOVE.W    D2,(A1)
        ; If the message does not come, the code starts again with the status, although it has the
        ; status.
        BSR.W     GetMsg
        BEQ.S     SCSIMgr.gotMsg
        MOVE.W    D0,(SP)
        BRA.S     SCSIMgr.checkTime
SCSIMgr.gotMsg:
        MOVEA.L   scoMessage(A6),A1             ; address for the message
        MOVE.W    D2,(A1)
SCSIMgr.completeDone:
        MOVE.W    (SP)+,scoResult(A6)
        MOVE.B    D7,G_State(A4)                ; release the bus
        MOVE.L    Ticks,scgLastTime(A4)
        MOVEQ     #12,D0                        ; 12 argument bytes
        BRA.S     SCSIStdExit
DoSCSIMsgIn:
        ; FUNCTION SCSIMsgIn (VAR message: INTEGER): OSErr.
        BSR.W     GetMsg
        BNE.S     SCSIMgr.exit
        MOVEA.L   smiMessage(A6),A1             ; address for the message
        MOVE.W    D2,(A1)
SCSIMgr.exit:
        MOVE.W    D0,smiResult(A6)
        MOVEQ     #4,D0                         ; 4 argument bytes
        BRA.S     SCSIStdExit
DoSCSIMsgOut:
        ; FUNCTION SCSIMsgOut (message: INTEGER): OSErr.
        MOVE.W    smoMessage(A6),D2
        BSR.W     SendMsg
        MOVE.W    D0,smoResult(A6)
        MOVEQ     #2,D0                         ; 2 argument bytes
        BRA.S     SCSIStdExit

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
; SCSIStdExit                                                                               $01A41A
;
; The end of all routines of the SCSI Manager. It removes the frame and the arguments, and returns
; to the program.
;
; In:    D0.W  number of argument bytes
; Out:   does not return here
; Uses:  D2-D7, A0, A2-A4, A6. All but A0 get the values that SCSIEntry saved
; Name:  Apple, SCSIMgrOld.a:696
; Apple: OS/SCSIMgr/SCSIMgrOld.a:696-701
;---------------------------------------------------------------------------------------------------
SCSIStdExit:
        MOVEM.L   (SP)+,D2-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0                      ; return address
        ADDA.W    D0,SP                         ; only the result stays on the stack
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; Arbitrate                                                                                 $01A426
;
; Gets the SCSI bus from the other devices. The chip puts the ID of this Macintosh on the data bus,
; and then the device with the highest ID gets the bus. If a different device gets it, the routine
; tries again, without a time limit.
;
; In:    A3.L  SCSI chip
;        A4.L  global variables
; Out:   D0.L  0, or scArbNBErr if the chip cannot start in 100 ms. Z flag agrees
; Uses:  D0-D2, D5, A0
; Name:  Apple, SCSIMgrOld.a:712
; Apple: OS/SCSIMgr/SCSIMgrOld.a:712-744
;---------------------------------------------------------------------------------------------------
Arbitrate:
        LEA       sICR(A3),A0
        MOVE.B    G_ID(A4),sODR+1(A3)           ; a write address of the chip is the read address plus 1
Arbitrate.ArbRetry:
        MOVEQ     #0,D1
        MOVE.W    TimeSCCDB,D1
        MULU.W    #100,D1
        MOVE.L    D1,D5
        SWAP      D5
        MOVE.B    D7,sMR+1(A3)                  ; stop the try before
        NOP
        MOVE.B    #iARB,sMR+1(A3)
Arbitrate.wait:
        BTST      #bAIP,(A0)                    ; did the arbitration start?
        DBNE      D1,Arbitrate.wait
        DBNE      D5,Arbitrate.wait
        BNE.S     Arbitrate.ArbStarted          ; yes
        MOVE.B    D7,sMR+1(A3)
        MOVEQ     #scArbNBErr,D0
        RTS
Arbitrate.ArbStarted:
        BSR.W     busdelay                      ; wait until the signals are stable
        BTST      #bLA,(A0)                     ; a different device got the bus
        BNE.S     Arbitrate.ArbRetry
        MOVEQ     #0,D0
        MOVEQ     #0,D2
        MOVE.B    sCDR(A3),D0                   ; all IDs
        MOVE.B    G_ID(A4),D2
        EOR.B     D2,D0                         ; without the ID of this Macintosh
        CMP.W     D0,D2
        BCS.S     Arbitrate.ArbRetry            ; there is a higher ID
        BTST      #bLA,(A0)                     ; look again
        BNE.S     Arbitrate.ArbRetry
        MOVEQ     #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; Select                                                                                    $01A484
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
; SendCMD_SCSISTUFF                                                                         $01A4E0
;
; Sends the bytes of a command block. The code makes the ACK signal for each byte.
;
; Each wait has a limit of 16 ms, also the wait for the first REQ. This is too short for some disk
; drives. The patch PA081 changes the limit to 256 ms (PatchSEROM.a:1225-1302).
;
; In:    A2.L  the bytes
;        D2.W  number of bytes, not 0
;        A3.L  SCSI chip
; Out:   D0.L  0, scCommErr (no REQ, or REQ stays on), or scPhaseErr (the device does not
;        want a command). Z flag agrees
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
; DataXfer                                                                                  $01A51C
;
; Moves the data of one TIB instruction, with the DMA mode of the chip. The processor moves each
; byte. The device sets REQ, and the chip answers with ACK.
;
; Polled: the code looks at the DMA request bit before each byte. Blind: the code looks only
;         before the first byte.
;         Then the hardware of the SE holds the processor until the chip has the next byte. If the
;         byte does not come, the hardware gives a bus error. Thus the routine puts SCSIBusErr in
;         the vector during the transfer.
;
; In:    D2.L  number of bytes
;        A2.L  address in memory
;        D3.L  6 = bDMAR
;        D4.W  low byte $FF = write, 0 = read, 1 = compare. Bit 15 = blind
;        A3.L  SCSI chip
;        A6.L  frame of SCSIMgr
; Out:   D0.W  0, or scPhaseErr, scCompareErr, scBusTOErr, scCommErr. Z flag agrees
;        D2.L  number of bytes, as before
; Uses:  D0, D1, D5, D6, A0, A2
; Name:  Apple, PatchIIROM.a:1242. PatchSEROM.a:1342 has ROMDataXfer with its address in the SE
; Doc:   Inside Macintosh: Devices, Using the SCSI Manager (polled and blind transfers)
;---------------------------------------------------------------------------------------------------
DataXfer:
        MOVE.L    D2,D0
        BEQ.W     DataXfer.Xfer_rts             ; no bytes: no error
        MOVEM.L   D2/A1,-(SP)
        MOVE.L    SP,-scSavedSP(A6)             ; for the bus error routine
        MOVE.L    BusErrVct,-scSavedVct(A6)
        LEA       SCSIBusErr(PC),A0
        MOVE.L    A0,BusErrVct
        TST.B     D4
        BPL.S     DataXfer.RdCmp                ; read or compare
        ; Write: wait for REQ, then start the DMA mode. This loop and the next ones have no time
        ;        limit: a device that stops here stops the Macintosh.
DataXfer.wreq:
        BTST      #bREQ,sCSR(A3)
        BEQ.S     DataXfer.wreq
        BSR.W     SCSIStartDMA
        BRA.S     DataXfer.ckphase
        ; Read: the DMA mode is on. Wait for a byte, or for a REQ. After a REQ, test the phase.
DataXfer.RdCmp:
        BTST      D3,sBSR(A3)
        BNE.S     DataXfer.BlChk                ; the first byte is there
        BTST      #bREQ,sCSR(A3)
        BEQ.S     DataXfer.RdCmp
DataXfer.ckphase:
        BTST      #bPM,sBSR(A3)
        BNE.S     DataXfer.BlChk                ; the correct phase
        MOVEQ     #scPhaseErr,D0
        BRA.W     DataXfer.Xfer_Done
        ; D2 and D5 = low and high word of the number of bytes, for 2 DBF instructions. Select one
        ; of 6 loops.
DataXfer.BlChk:
        MOVEQ     #0,D0
        MOVE.L    D2,D5
        SWAP      D5
        TST.W     D4
        BMI.S     DataXfer.BlkStart             ; blind
        TST.B     D4
        BPL.S     DataXfer.polledIn             ; polled read or compare
        LEA       sODR+dACKRd+1(A3),A1          ; the write address for DMA data
        BRA.S     DataXfer.SnWr1
DataXfer.polledIn:
        LEA       sIDR+dACKRd(A3),A0            ; the read address for DMA data
        BEQ.S     DataXfer.SnRd1                ; the flags are from the TST.B: 0 = read
        BRA.S     DataXfer.SnCmp1
        ; Polled compare. It reads all bytes, also after a difference.
DataXfer.SnCmp:
        BTST      D3,sBSR(A3)
        BEQ.S     DataXfer.SnCmpChk             ; no byte
        MOVE.B    (A0),D1
        CMP.B     (A2)+,D1
        BEQ.S     DataXfer.SnCmp1
        MOVEQ     #scCompareErr,D0
DataXfer.SnCmp1:
        DBF       D2,DataXfer.SnCmp
        DBF       D5,DataXfer.SnCmp
        BRA.W     DataXfer.Xfer_Done
DataXfer.SnCmpChk:
        BTST      #bPM,sBSR(A3)
        BNE.S     DataXfer.SnCmp                ; the phase is correct: wait
        BRA.S     DataXfer.RdPhaseErr
        ; Polled read.
DataXfer.SnRd:
        BTST      D3,sBSR(A3)
        BEQ.S     DataXfer.SnRdChk
        MOVE.B    (A0),(A2)+
DataXfer.SnRd1:
        DBF       D2,DataXfer.SnRd
        DBF       D5,DataXfer.SnRd
        BRA.S     DataXfer.Xfer_Done
DataXfer.SnRdChk:
        BTST      #bPM,sBSR(A3)
        BNE.S     DataXfer.SnRd                 ; the phase is correct: wait
DataXfer.RdPhaseErr:
        MOVEQ     #scPhaseErr,D0                ; the device has no more data
        BRA.S     DataXfer.Xfer_Done
        ; Polled write.
DataXfer.SnWr:
        BTST      D3,sBSR(A3)
        BEQ.S     DataXfer.SnWrChk
        MOVE.B    (A2)+,(A1)
DataXfer.SnWr1:
        DBF       D2,DataXfer.SnWr
        DBF       D5,DataXfer.SnWr
        BRA.S     DataXfer.wrEnd
DataXfer.SnWrChk:
        BTST      #bPM,sBSR(A3)
        BNE.S     DataXfer.SnWr
        MOVEQ     #scPhaseErr,D0
        BRA.S     DMAOff
        ; Blind transfers. The code waits for the first byte, but not for the bytes after it.
DataXfer.BlkStart:
        LEA       sIDR+dACKRd(A3),A0
        LEA       sODR+dACKRd+1(A3),A1
DataXfer.DRQSync:
        BTST      D3,sBSR(A3)
        BEQ.S     DataXfer.DRQSync
        TST.B     D4
        BEQ.S     DataXfer.StartBlRd
        BMI.S     DataXfer.StartBlWr
        BSR.S     BlCmp1
        BRA.S     DataXfer.Xfer_Done
DataXfer.StartBlRd:
        BSR.S     BlRd1
        BRA.S     DataXfer.Xfer_Done
DataXfer.StartBlWr:
        BSR.W     BlWr1
        ; The end of a write operation. The last byte is in the chip, but possibly the device does
        ; not have it. Wait until the chip wants one more byte, or until the phase changes. The
        ; limit is only 2.5 ms. After this time the result is scCommErr. The 1994 source has no
        ; limit here (SCSIMgrHW.a:762-767). The patch for SCSIWBlind also has none
        ; (PatchSEROM.a:1712-1724).
DataXfer.wrEnd:
        MOVE.W    TimeSCCDB,D1
DataXfer.WrDone:
        BTST      D3,sBSR(A3)
        BNE.S     DMAOff
        BTST      #bPM,sBSR(A3)
        BEQ.S     DMAOff
        DBF       D1,DataXfer.WrDone
        MOVEQ     #scCommErr,D0
DMAOff:
        ; Each write instruction of the TIB ends the DMA mode here, and the next one starts it again.
        ; Thus an interrupt can make the time between 2 blocks long. This shows an error in Quantum
        ; disks of version 7.9: after 482 microseconds, the last byte of the block is not correct.
        ; The patch for SCSIWBlind keeps the DMA mode on for the full TIB. It sends the first byte
        ; of the next block before it waits (PatchSEROM.a:1434-1730).
        MOVE.B    D7,sMR+1(A3)                  ; DMA mode off
        MOVE.B    D7,sICR+1(A3)                 ; release the data signals
DataXfer.Xfer_Done:
        MOVE.L    -scSavedVct(A6),BusErrVct
        MOVEM.L   (SP)+,D2/A1
        TST.W     D0
DataXfer.Xfer_rts:
        RTS

;---------------------------------------------------------------------------------------------------
; SCSIBusErr                                                                                $01A630
;
; The bus error routine during a data transfer. A bus error here tells that the device did not send
; or get a byte in time. The routine does not continue the instruction that caused it. It sets the
; stack back to its condition in DataXfer, and that routine returns with an error.
;
; There is no test of the address. In the SE, an address without a device
; gives no bus error. An access to the
; data of the SCSI chip can wait and then cause one, in the SE after 265 ms. The only other access
; that can do this is to an expansion card of an SE. The Classic has no slot for a card.
; A bus error from a card in an interrupt routine during the transfer also comes here. Then the
; interrupt routine does not end, and the interrupt level stays high after the return to the
; program. The patch for SCSIWBlind tests an address, but reads it 4 bytes too low in the stack.
; Thus it gives each bus error to the handler of the system (PatchSEROM.a:1751-1787).
;
; In:    (SP)  the exception frame of the bus error
;        A3.L  SCSI chip
;        A6.L  frame of the SCSI Manager
; Out:   D0.L  scBusTOErr, or scPhaseErr if the device is in a different phase
; Uses:  D0, D2, A1. D2 and A1 get the values that DataXfer saved
; Name:  ours. The BusErrHandler of Apple (PatchIIROM.a:1424) has other code
; Doc:   Guide to the Macintosh Family Hardware, second edition, page 126
;---------------------------------------------------------------------------------------------------
SCSIBusErr:
        MOVEA.L   -scSavedSP(A6),SP             ; remove the data of the exception
        MOVEQ     #scBusTOErr,D0
        BTST      #bPM,sBSR(A3)
        BNE.S     DMAOff                        ; the device is too slow
        MOVEQ     #scPhaseErr,D0                ; the device changed the phase
        BRA.S     DMAOff                        ; into DataXfer
BlCmp:
        ; The loop of BlCmp1. BlCmp1 below starts it at its count instruction.
        MOVE.B    (A0),D1                       ; the next byte from the chip
        CMP.B     (A2)+,D1
        BEQ.S     BlCmp1
        MOVEQ     #scCompareErr,D0

;---------------------------------------------------------------------------------------------------
; BlCmp1                                                                                    $01A64A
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
; Name:  Apple, PatchIIROM.a:1088 (ROMBlCmp1), with the address of this routine in the Mac II
;
;---------------------------------------------------------------------------------------------------
BlCmp1:
        DBF       D2,BlCmp
        DBF       D5,BlCmp
        RTS

;---------------------------------------------------------------------------------------------------
; BlRd1                                                                                     $01A654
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
        MOVE.L    D1,D6
        SWAP      D6                            ; D6 = high word of the number of blocks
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
        DBF       D6,BlRd1.block
        BRA.S     BlRd1.rest
BlRd1.byte:
        MOVE.B    (A0),(A2)+
BlRd1.rest:
        DBF       D2,BlRd1.byte                 ; the bytes after the blocks
        RTS

;---------------------------------------------------------------------------------------------------
; BlWr1                                                                                     $01A6E0
;
; Writes bytes from memory to the device, blind, in blocks of 64 bytes. It is the same as
; BlRd1 in the other direction.
;
; In:    A1.L  write address for DMA data
;        A2.L  address in memory
;        D2.L  number of bytes, not 0
;        D3.L  6: a shift by 6 bits divides by 64
;        D7.L  0: bit number 0
; Out:   none
; Uses:  D1, D2, D5, D6, A2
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
        MOVE.L    D1,D6
        SWAP      D6                            ; D6 = high word of the number of blocks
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
        DBF       D6,BlWr1.block
        BRA.S     BlWr1.rest
BlWr1.byte:
        MOVE.B    (A2)+,(A1)
BlWr1.rest:
        DBF       D2,BlWr1.byte                 ; the bytes after the blocks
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
; GetStat                                                                                   $01A794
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
; GetMsg                                                                                    $01A7BC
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
        MOVE.B    #iACK,sICR+1(A3)
        BSR.W     wfnREQ
        BNE.S     GetMsg.exit
        MOVE.B    D7,sICR+1(A3)
        MOVEQ     #0,D0
GetMsg.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; SendMsg                                                                                   $01A7E6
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
        BSR.W     wfnREQ
        BNE.S     SendMsg.exit
        MOVE.B    D7,sICR+1(A3)
        MOVEQ     #0,D0
SendMsg.exit:
        RTS

;---------------------------------------------------------------------------------------------------
; busdelay                                                                                  $01A816
;
; Waits until the signals of the bus are stable. The loop has 49 passes. The time thus changes with
; the speed of the processor.
;
; In:    none
; Out:   none
; Uses:  D0
; Name:  Apple, SCSIMgrOld.a:931
; Apple: OS/SCSIMgr/SCSIMgrOld.a:931-936 (the later source uses TimeDBRA)
;---------------------------------------------------------------------------------------------------
busdelay:
        MOVEQ     #$30,D0
busdelay.wait:
        DBF       D0,busdelay.wait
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
; Name:  ours. ResetBus of Apple (SCSIMgrNew.a:244) has other code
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
; wfnREQ                                                                                    $01A898
;
; Waits until the device sets its REQ signal off. This shows that it saw the ACK signal.
;
; In:    A3.L  SCSI chip
; Out:   D0.L  0, or scCommErr after approximately 16 ms. Z flag agrees
; Uses:  D0, D1, D5
; Name:  Apple, SCSIMgrOld.a:964
; Apple: OS/SCSIMgr/SCSIMgrOld.a:964-979 (the time limit is 256 ms there)
;---------------------------------------------------------------------------------------------------
wfnREQ:
        MOVEQ     #0,D1
        MOVE.W    TimeSCCDB,D1
        LSL.L     #4,D1                         ; 16 ms
        MOVE.L    D1,D5
        SWAP      D5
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
; wfREQ                                                                                     $01A8BC
;
; Waits until the device sets its REQ signal. This shows that it wants to send or get a byte.
;
; The time limit is short. Apple changed it to 256 ms in later versions, because some devices are
; slower.
;
; In:    A3.L  SCSI chip
; Out:   D0.L  0, or scCommErr after approximately 16 ms. Z flag agrees
; Uses:  D0, D1, D5
; Name:  Apple, SCSIMgrOld.a:987
; Apple: OS/SCSIMgr/SCSIMgrOld.a:987-1002, history at line 105
;---------------------------------------------------------------------------------------------------
wfREQ:
        MOVEQ     #0,D1
        MOVE.W    TimeSCCDB,D1
        LSL.L     #4,D1                         ; 16 ms
        MOVE.L    D1,D5
        SWAP      D5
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
; CyclePhase                                                                                $01A8E0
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
; CheckPhase                                                                                $01A94C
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
