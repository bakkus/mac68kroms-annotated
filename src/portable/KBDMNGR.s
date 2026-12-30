; KBDMNGR.s
; Apple Desktop Bus Manager, keyboard and mouse (OS/ADBMgr/ADBMgr.a)
; $0053B8-$005EC2
;
; This module sends commands to the devices on the Apple Desktop Bus (ADB) and gets their data. It
; also has the drivers of the keyboard and the mouse, and the trap _KeyTrans, which makes characters
; from key codes. Programs use _ADBOp for a command and _SetADBInfo to install a driver.
;
; THE POWER CHIP. The power chip controls the bus. The ROM does not use the shift register of the
; VIA, and there are no state bits on port B. A command goes to the power chip as one message, with
; _PMgrOp and pMgrADB: the ADB command, a byte of flags, the number of data bytes, and the data.
; When the reply is there, the power chip makes an interrupt. PMGRINT in POWERMNGR.s finds the cause
; and calls FDBShiftInt through Lvl1DT. FDBShiftInt gets the full reply in the same form with the
; command readADB. The flags of a reply are:
;
;     bit 2      this is the poll
;     bit 3      a device asked for service (SRQ)
;     bit 4      no device sent data
;
; COMMANDS. Bits 7-4 of a command are the address of the device. Bits 3-2 are the type: 2 = Listen,
; which sends data to a register of the device, and 3 = Talk, which reads one. Bits 1-0 are the
; register. A Reset is command 0. A keyboard starts at address 2, and a mouse at address 3.
;
; HOW A COMMAND WORKS.
;
;     1. ADBOp sends the command. If a command of _ADBOp is not complete, the new one goes into a
;        queue of 8 entries. A poll does not stop a new command.
;     2. FDBShiftInt puts the data into the buffer and continues at ADBReplyDone.
;     3. ADBCallDone writes the number of data bytes into the length byte, and calls the completion
;        routine, also if no device sent data. For poll data, the routine is the driver.
;     4. ADBReplyDone sends the next command of the queue. If the queue is empty and no poll is
;        active, ADBPollDevice starts the poll of the device of the last command, or of the mouse if
;        that device has no entry. After a command to address 0, the poll is for address 0.
;
; THE POLL. The power chip sends Talk register 0 to one device again and again, without work for the
; 68000. If a different device has data, the reply has the SRQ flag. The module then sends Talk
; register 0 to each device of the table, until one has data. The poll continues with that device.
;
; VARIABLES. ADBBase points to a block of 370 bytes, and A3 has this address in most routines.
; InitADBVars makes the block. The command queue is at $C0, and the other variables start at $130.
; The block starts with the device table, which has 16 entries of 12 bytes:
;
;     0      the type of the device (handler ID)
;     1      its first address
;     2      its current address, 0 = a free entry
;     4      its driver
;     8      the data area of the driver
;
; THE START. InitADB sends a Reset, and then looks for a device at each of the 16 addresses. It is
; possible that 2 devices have the same address. To find them, the scan moves each device to a free
; address and looks if one more device is at the first address. It does this 50 times. A keyboard
; and a mouse get an entry also if they are not there. BootMe in MYBOOT.s calls InitADBDrvr,
; which starts the drivers from the 'ADBS' resources. After a sleep, WAKEUP calls _ADBReInit if the
; table has more than 2 devices.
;
; FROM A KEY TO AN EVENT. These steps occur at interrupt level.
;
;     1. KbdDrvr gets 2 key codes. KeyIn changes each to a virtual key code with a 'KMAP', and
;        records the key in KeyMap.
;     2. KeyTrans finds the character in a 'KCHR'. It also processes the dead keys.
;     3. PostIt calls _PostEvent. For a key that goes down, it also keeps the message in
;        HiKeyLast and KeyLast. OSEventAvail in EVENTS.s makes the autoKey events from this message.
;
; FROM THE MOUSE TO THE CURSOR. MouseDrvr adds a movement to MTemp and sets CrsrNew. At the next 60
; Hz interrupt, CrsrVBLTask in CRSRCORE.s moves the cursor. A movement makes no event. A change of
; the button changes MBState and makes an event.
;
; FAULTS. ADBPollDevice, ADBRunOp, ADBSendCmd, ADBEnqueue, MouseDrvr, PostIt, KbdListen,
; CountADBs and KbdInstall have faults.

;---------------------------------------------------------------------------------------------------
; InitADB                                                                                   $0053B8
;
; Starts the Apple Desktop Bus, at boot. The routine clears the key maps, sets the 4 control inputs
; of the VIA to interrupt when they fall, and continues in ADBReInitCore. The ADB has no line of the
; VIA here: it is behind the power chip. InitADBVars allocates the ADB variables before this call.
;
; In:    ADBBase  the ADB variable block, 370 bytes, all zero
; Out:   the device table in that block is complete, and the first poll is active
; Uses:  D0, D1, A0-A3, SR (the interrupt mask becomes 0)
; Apple: OS/ADBMgr/ADBMgr.a:787-797
; Map:   KBDMNGR and INITADB
;---------------------------------------------------------------------------------------------------
InitADB:
KBDMNGR:
        CLR.B     KbdType                       ; no keyboard at this time
        BSR.W     RSetKMap
        MOVEA.L   ADBBase,A3                    ; A3 = the ADB variables, in most of this module
        MOVEA.L   ADBBase,A3                    ; A3 = the ADB variables, in most of this module
        LEA       FDBTask(PC),A0                ; a hook for a VBL task: it only returns
        MOVE.L    A0,JKybdTask
        MOVEA.L   VIA,A1                        ; A1 = the VIA
        CLR.B     vPCR(A1)                      ; the 4 control signals are inputs: CA1 and CA2 interrupt when they fall

;---------------------------------------------------------------------------------------------------
; ADBReInitCore                                                                             $0053D8
;
; Finds all devices on the Apple Desktop Bus and gives each a different address. Then it makes sure
; that the device table has a keyboard and a mouse, and installs the tables for each keyboard. The
; scan operates at interrupt level, as a chain of completion routines. This routine waits for its
; end.
;
; In:    A3.L  the ADB variables, all zero
; Out:   the device table is complete, and the first poll is active
; Uses:  D0, D1, A0-A2, SR (the interrupt mask becomes 0)
; Apple: OS/ADBMgr/ADBMgr.a:814-830
; Name:  ours, the second part of ReInit in ADBMgr.a:808
;---------------------------------------------------------------------------------------------------
ADBReInitCore:
        BSET      #fDBQEmpty,fDBFlag(A3)
        LEA       startCQ(A3),A0                ; an empty queue: its 3 pointers are the same
        MOVE.L    A0,fQBegPtr(A3)
        MOVE.L    A0,fQHeadPtr(A3)
        MOVE.L    A0,fQEntPtr(A3)
        LEA       endCQ(A3),A0
        MOVE.L    A0,fQEndPtr(A3)
        BSET      #fDBInit,fDBFlag(A3)          ; the scan is in progress
        BSR.S     ADBBusReset                   ; start the chain: a Reset command
        ANDI.W    #$F8FF,SR                     ; enable all interrupts: the scan uses them
ADBReInitCore.wait:
        BTST      #fDBInit,fDBFlag(A3)          ; the last routine of the chain clears the flag
        BNE.S     ADBReInitCore.wait
        JSR       DefaultDev(PC)                ; add a keyboard and a mouse if the scan did not find them
        JSR       KbdInstall(PC)                ; the KCHR and KMAP tables for each keyboard
        RTS

;---------------------------------------------------------------------------------------------------
; ADBBusReset                                                                               $005414
;
; Sends a Reset command to all devices on the bus. This is the first link of the start-up scan. The
; scan continues at ADBPollAddr when the command is complete.
;
; In:    A3.L  the ADB variables
; Uses:  D0, A0, A1
; Name:  ours. Apple: InitDevT, ADBMgr.a:848. There the scan is one routine, and not a chain
; Apple: OS/ADBMgr/ADBMgr.a:1012-1015
;---------------------------------------------------------------------------------------------------
ADBBusReset:
        LEA       fDBPBuff(A3),A0               ; the manager has a buffer for the data that comes
        MOVE.L    A0,adbBuff(A3)
        LEA       ADBPollAddr(PC),A0
        MOVE.L    A0,adbComp(A3)                ; the routine for the time after the Reset
        CLR.B     fDBCmd(A3)                    ; command 0: Reset
        CLR.B     fDBCnt(A3)                    ; no data
        CLR.B     fDBAuFlag(A3)
        BSR.W     ADBSendCmd
        RTS
ADBPollAddr:
        ; In Apple's source this is PollNext (ADBMgrPatch.a:976).
        ; This is link 2 of the chain. It sends Talk register 3 to the address in initAddr, which
        ; starts at 0.
        LEA       ADBPollDone(PC),A0            ; next: look at the data that comes back
        MOVE.B    initAddr(A3),D0               ; which device is at this address?
        BSR.W     TalkR3
        RTS

;---------------------------------------------------------------------------------------------------
; ADBPollDone                                                                               $005444
;
; The completion routine for each Talk register 3 of ADBPollAddr. A device that sent data gets an
; entry in the device table. After address 15 the routine starts to look for devices that have the
; same address. To find them, it moves each device to a free address.
;
; If a device answers at address 0, its entry has address 0. For CountADBs and FindFDBInfo, this is
; the end of the entries. DefaultDev then replaces this entry with the entry of a keyboard.
;
; In:    A3.L  the ADB variables. initAddr is the address, fDBByte1 is the handler ID of the device
; Uses:  D0-D2, A0, A1
; Apple: OS/ADBMgr/ADBMgr.a:852-917
;---------------------------------------------------------------------------------------------------
ADBPollDone:
        BTST      #adbPmNoReply,fDBAuFlag(A3)
        BNE.S     ADBPollDone.NoDevice          ; no device at this address
        MOVEQ     #0,D1
        MOVE.B    devTOffset(A3),D1             ; D1 = the next free entry of the device table
        MOVE.B    fDBByte1(A3),D0               ; the handler ID: which type of device
        MOVE.B    D0,fDBDevTy(A3,D1.W)
        MOVE.B    initAddr(A3),D0
        MOVE.B    D0,fDBOAddr(A3,D1.W)          ; the address that the device starts with
        MOVE.B    D0,fDBAddr(A3,D1.W)           ; its current address
        CMPI.B    #kbdAddr,D0
        BNE.S     ADBPollDone.notKbd
        LEA       KbdDrvr(PC),A0                ; a keyboard: the ROM has its driver
        MOVE.L    A0,fDBCRA(A3,D1.W)
ADBPollDone.notKbd:
        CMPI.B    #mouseAddr,D0
        BNE.S     ADBPollDone.counted
        LEA       MouseDrvr(PC),A0              ; a mouse: the ROM has its driver
        MOVE.L    A0,fDBCRA(A3,D1.W)
ADBPollDone.counted:
        ADDI.W    #fRecSize,D1
        MOVE.B    D1,devTOffset(A3)
        MOVE.W    hasDev(A3),D2
        BSET      D0,D2                         ; note that this address has a device
        MOVE.W    D2,hasDev(A3)
ADBPollDone.NoDevice:
        MOVE.B    initAddr(A3),D0
        ADDQ.W    #1,D0
        MOVE.B    D0,initAddr(A3)
        CMPI.B    #numFDBAdr,D0
        BNE.S     ADBPollAddr                   ; go to the next address
        MOVE.W    hasDev(A3),D0
        BEQ.S     ADBPollDone.ChgExit           ; no devices at all
        MOVE.W    D0,devMap(A3)
        ; If 2 keyboards are at address 2, the scan finds only one of them. Move the device away,
        ; and then examine its first address again.
        ; The routine makes 50 cycles. Technical Note HW 01 gives the cause: 2 devices can send the
        ; same random number, and then they do not see the collision.
ADBPollDone.movLoop:
        ST        initAddr(A3)                  ; the next step adds 1: address 0
ChgNext:
        ADDQ.B    #1,initAddr(A3)
        BSR.W     GNextAddr                     ; D0 = the next address that has a device
        BPL.S     ADBPollDone.move
        MOVE.B    fDBMvCnt(A3),D0               ; end of a cycle
        ADDQ.W    #1,D0
        MOVE.B    D0,fDBMvCnt(A3)
        CMPI.B    #moveTime,D0
        BNE.S     ADBPollDone.movLoop
        BRA.S     ADBPollDone.ChgExit           ; 50 cycles are sufficient
ADBPollDone.move:
        BSR.W     GEmptyAddr                    ; D0 = a free address
        BMI.S     ADBPollDone.ChgExit           ; none free: stop
        LEA       MovAddr(PC),A0                ; next: examine the initial address again
        MOVE.B    D0,newAddr(A3)
        MOVE.B    D0,D1                         ; D1 = the new address
        MOVE.B    initAddr(A3),D0               ; D0 = the initial address
        BSR.W     ListenR3                      ; tell the device to move
        RTS
        ; The scan is complete. Start the poll of the mouse, and let ADBReInitCore continue.
ADBPollDone.ChgExit:
        MOVE.B    #(mouseAddr<<4)+talkCmd,fDBCmd(A3)
        LEA       MouseDrvr(PC),A0              ; no effect: the next call writes adbComp again
        MOVE.L    A0,adbComp(A3)
        BCLR      #fDBInit,fDBFlag(A3)
        JSR       ADBPollDevice(PC)
        RTS

;---------------------------------------------------------------------------------------------------
; MovAddr                                                                                   $005502
;
; The completion routine for the command that moves a device to a new address. It sends Talk
; register 3 to the initial address, to find if there is one more device.
;
; In:    A3.L  the ADB variables. initAddr is the initial address
; Uses:  D0, A0, A1
; Apple: OS/ADBMgr/ADBMgr.a:924-925
; Name:  Apple, ADBMgr.a:919
;---------------------------------------------------------------------------------------------------
MovAddr:
        LEA       MovBack(PC),A0                ; next: look at the data that comes back
        MOVE.B    initAddr(A3),D0
        BRA.W     TalkR3

;---------------------------------------------------------------------------------------------------
; MovBack                                                                                   $00550E
;
; The completion routine for the Talk register 3 to the initial address, after a device moved away
; from it. If data came back, 2 devices had this address. Then the device that moved stays at its
; new address, and gets an entry. If no data came back, the device must go back.
;
; In:    A3.L  the ADB variables. initAddr is the initial address, newAddr the new one
; Uses:  D0-D3, A0, A1
; Apple: OS/ADBMgr/ADBMgr.a:931-941
;---------------------------------------------------------------------------------------------------
MovBack:
        BTST      #adbPmNoReply,fDBAuFlag(A3)
        BNE.S     MovBack.alone                 ; no data: only one device had this address
        BSR.S     CopyEntry                     ; D1 = the initial entry
        MOVE.B    fDBByte1(A3),fDBDevTy(A3,D1.W) ; this entry gets the type of the device that stayed
        BRA.S     ChgNext                       ; continue with the next device
MovBack.alone:
        LEA       CKNewAdr(PC),A0               ; next: make sure that the new address is empty
        MOVE.B    initAddr(A3),D1               ; D1 = the initial address: go back to it
        MOVE.B    newAddr(A3),D0                ; D0 = the current address of the device
        BRA.W     ListenR3

;---------------------------------------------------------------------------------------------------
; CKNewAdr                                                                                  $005530
;
; The completion routine for the command that moves a device back to its initial address. It sends
; Talk register 3 to the new address, to find if a device stayed there.
;
; In:    A3.L  the ADB variables. newAddr is the new address
; Uses:  D0, A0, A1
; Apple: OS/ADBMgr/ADBMgr.a:947-948
; Name:  Apple, ADBMgr.a:943
;---------------------------------------------------------------------------------------------------
CKNewAdr:
        LEA       AddEntry(PC),A0               ; next: look at the data that comes back
        MOVE.B    newAddr(A3),D0
        BRA.S     TalkR3

;---------------------------------------------------------------------------------------------------
; AddEntry                                                                                  $00553A
;
; The completion routine for the Talk register 3 to the new address, after the device got the
; command to go back. If data came back, a device stayed there. It gets an entry in the device
; table. Then the scan continues with the next device.
;
; In:    A3.L  the ADB variables. newAddr is the new address
; Uses:  D0-D3, A0, A1
; Apple: OS/ADBMgr/ADBMgr.a:955-962
;---------------------------------------------------------------------------------------------------
AddEntry:
        BTST      #adbPmNoReply,fDBAuFlag(A3)
        BNE.S     AddEntry.ExitEntry            ; no data: the new address is free again
        BSR.S     CopyEntry                     ; D2 = the end of the new entry
        MOVE.B    fDBByte1(A3),fDBDevTy-fRecSize(A3,D2.W) ; the new entry gets the type of the device there
AddEntry.ExitEntry:
        BRA.W     ChgNext                       ; continue with the next device

;---------------------------------------------------------------------------------------------------
; CopyEntry                                                                                 $00554E
;
; Makes a new entry in the device table for the device at the address in newAddr. The new entry is a
; copy of the entry of the initial address. Thus fDBOAddr and the driver stay the same.
;
; In:    A3.L  the ADB variables. initAddr is the initial address, newAddr the new one
; Out:   D1.W  offset of the initial entry
;        D2.W  offset of the byte after the new entry
; Uses:  D0-D3
; Apple: OS/ADBMgr/ADBMgr.a:975-1001, CopyEntry
; Name:  Apple, ADBMgr.a:975
;---------------------------------------------------------------------------------------------------
CopyEntry:
        MOVEQ     #0,D0
        MOVEQ     #0,D1
        MOVE.B    newAddr(A3),D0
        MOVE.W    devMap(A3),D1
        BSET      D0,D1                         ; the new address has a device
        MOVE.W    D1,devMap(A3)
        MOVEQ     #0,D1
        MOVE.B    initAddr(A3),D0
CopyEntry.find:
        CMP.B     fDBAddr(A3,D1.W),D0           ; look for the entry of the initial address
        BEQ.S     CopyEntry.found
        ADDI.W    #fRecSize,D1                  ; no check for the end: the entry is always there
        BRA.S     CopyEntry.find
CopyEntry.found:
        MOVEQ     #0,D2
        MOVE.B    devTOffset(A3),D2             ; D2 = the first free entry
        MOVE.L    fDBDevTy(A3,D1.W),D3          ; the type, the 2 addresses and a byte that has no use
        MOVE.L    D3,fDBDevTy(A3,D2.W)
        MOVE.L    fDBCRA(A3,D1.W),D3            ; the driver, but not its data area
        MOVE.L    D3,fDBCRA(A3,D2.W)
        MOVE.B    newAddr(A3),D0
        MOVE.B    D0,fDBAddr(A3,D2.W)           ; only the current address is different
        ADDI.W    #fRecSize,D2
        MOVE.B    D2,devTOffset(A3)
        RTS

;---------------------------------------------------------------------------------------------------
; TalkR3                                                                                    $00559A
;
; Sends Talk register 3 to a device. The device sends 2 bytes back, and byte 1 is its handler ID.
; Only the start-up scan uses this routine. It returns immediately. The interrupt handler calls the
; completion routine when the data is there.
;
; In:    D0.B  the address of the device
;        A0.L  the completion routine
;        A3.L  the ADB variables
; Uses:  D0, A0, A1
; Name:  Apple, ADBMgr.a:1027
; Apple: OS/ADBMgr/ADBMgr.a:1027-1029, TalkR3
;---------------------------------------------------------------------------------------------------
TalkR3:
        MOVE.L    A0,adbComp(A3)
        LSL.B     #4,D0                         ; the address is in the high 4 bits of a command
        ORI.B     #talkCmd+3,D0
        MOVE.B    D0,fDBCmd(A3)
        CLR.B     fDBCnt(A3)                    ; no data to send
        CLR.B     fDBAuFlag(A3)
        BSR.W     ADBSendCmd
        RTS

;---------------------------------------------------------------------------------------------------
; ListenR3                                                                                  $0055B6
;
; Tells a device to move to a different address. The routine sends Listen register 3 with the new
; address and the handler ID $FE. For $FE, a device moves only if it did not find a collision when
; it sent data. Thus, if 2 devices have the same address, one moves and one stays.
;
; In:    D0.B  the address of the device
;        D1.B  its new address
;        A0.L  the completion routine
;        A3.L  the ADB variables
; Uses:  D0, A0, A1
; Name:  Apple, ADBMgr.a:1042
; Apple: OS/ADBMgr/ADBMgr.a:1042-1056, ListenR3
; Doc:   Inside Macintosh: Devices (1994), page 5-13, table 5-4
;---------------------------------------------------------------------------------------------------
ListenR3:
        MOVE.L    A0,adbComp(A3)
        MOVE.B    D1,fDBPBuff(A3)               ; byte 0: the new address
        MOVE.B    #$FE,fDBByte1(A3)             ; byte 1: move only if you did not find a collision
        LSL.B     #4,D0                         ; the address is in the high 4 bits of a command
        ORI.W     #listenCmd+3,D0
        MOVE.B    D0,fDBCmd(A3)
        MOVE.B    #2,fDBCnt(A3)                 ; 2 bytes
        CLR.B     fDBAuFlag(A3)
        BSR.W     ADBSendCmd
        RTS

;---------------------------------------------------------------------------------------------------
; GNextAddr                                                                                 $0055DE
;
; Finds the next address that has a device, for the cycle that moves the devices.
;
; In:    A3.L  the ADB variables. The search starts at initAddr
; Out:   D0.L  the address, also in initAddr, or -1 if there are no more
;        CCR   N = 1 if there are no more
; Uses:  D0, D1
; Apple: OS/ADBMgr/ADBMgr.a:1065-1079
;---------------------------------------------------------------------------------------------------
GNextAddr:
        MOVEQ     #0,D0
        MOVEQ     #0,D1
        MOVE.B    initAddr(A3),D0
        MOVE.W    devMap(A3),D1
GNextAddr.test:
        BTST      D0,D1
        BNE.S     GNextAddr.found               ; this address has a device
        ADDQ.W    #1,D0
        CMPI.W    #numFDBAdr,D0
        BLT.S     GNextAddr.test
        MOVEQ     #-1,D0                        ; no more devices
        RTS
GNextAddr.found:
        MOVE.B    D0,initAddr(A3)               ; this also clears the N flag
        RTS

;---------------------------------------------------------------------------------------------------
; GEmptyAddr                                                                                $005600
;
; Finds a free address to which a device can move. It starts at address 15, because devices start at
; the low addresses.
;
; In:    A3.L  the ADB variables
; Out:   D0.W  the address, or -1 if all 16 addresses are in use
;        CCR   N = 1 if all are in use
; Uses:  D0, D1
; Apple: OS/ADBMgr/ADBMgr.a:1092-1098
; Name:  Apple, ADBMgr.a:1092
;---------------------------------------------------------------------------------------------------
GEmptyAddr:
        MOVEQ     #0,D1
        MOVEQ     #numFDBAdr-1,D0
        MOVE.W    devMap(A3),D1                 ; N = bit 15 of the map
GEmptyAddr.test:
        BTST      D0,D1
        BEQ.S     GEmptyAddr.done               ; free. N is 0 also for address 15, because bit 15 of the map is then 0
        SUBQ.W    #1,D0
        BPL.S     GEmptyAddr.test
GEmptyAddr.done:
        RTS

;---------------------------------------------------------------------------------------------------
; FDBTask                                                                                   $005612
;
; Does nothing. InitADB puts the address of this routine in JKybdTask, the hook for a keyboard task.
; The ADB needs no such task, because the power chip makes an interrupt when a device has data.
; After it, at ADBReplyDone, is the second part of FDBShiftInt.
;
; Uses:  none
; Name:  Apple, ADBMgr.a:1107
; Apple: OS/ADBMgr/ADBMgr.a:1107
;---------------------------------------------------------------------------------------------------
FDBTask:
        RTS
ADBReplyDone:
        ; ADBReplyDone. The reply of the power chip is in the ADB variables, and A3 has their
        ; address. There are 6 conditions: The start-up scan is in progress: the completion routine
        ; is the next link of the scan. The command of _ADBOp is complete: call its completion
        ; routine, also if no device sent data. Then send the next command of the queue, or start
        ; the poll of the same device. A poll or a scan got data: the driver of the device gets it,
        ; and the poll is for this device after that. The poll got no data, but a device asked for
        ; service (SRQ): send Talk to each device in turn. The scan for a service request got no
        ; data from this device: go to the next one. The poll got no data, and there is no request
        ; of a device: no work.
        BTST      #fDBInit,fDBFlag(A3)
        BEQ.S     FDBTask.notInit
        MOVEA.L   adbComp(A3),A0
        JMP       (A0)
FDBTask.notInit:
        BTST      #adbBusy,fDBFlag(A3)
        BEQ.S     FDBTask.poll                  ; the reply is for a poll
FDBTask.haveData:
        BCLR      #adbBusy,fDBFlag(A3)
        BSR.W     ADBCallDone                   ; ADBCallDone
        BTST      #adbBusy,fDBFlag(A3)
        BEQ.S     FDBTask.next
        RTS                                     ; the completion routine sent a command
FDBTask.next:
        BTST      #fDBQEmpty,fDBFlag(A3)
        BNE.S     FDBTask.queueEmpty
        BSR.W     ADBDequeue                    ; the parameters of the next command
        BRA.W     ADBRunOp
FDBTask.queueEmpty:
        BTST      #adbAutoPoll,fDBFlag(A3)
        BEQ.W     ADBPollDevice                 ; start the poll
        RTS                                     ; the power chip continues its poll
FDBTask.poll:
        BTST      #adbPmNoReply,fDBAuFlag(A3)
        BEQ.S     FDBTask.haveData              ; there is data
        BTST      #adbSrqScan,fDBFlag(A3)
        BNE.W     ADBScanNext                   ; the next device of the scan
        BTST      #pMgrSRQ,fDBAuFlag(A3)
        BNE.W     ADBScanFirst                  ; start the scan
        RTS                                     ; no data and no request

;---------------------------------------------------------------------------------------------------
; FDBShiftInt                                                                               $005678
;
; The interrupt for data of the ADB. The name comes from the older machines, where the shift
; register of the VIA moves each byte. Here the power chip has the complete reply, and PMGRINT calls
; this routine. The routine gets the reply with one command: the ADB command, a byte with flags, the
; number of data bytes, and these bytes (8 at most). It puts them into the ADB variables and into
; the buffer of the command, and continues at ADBReplyDone. Bits of the flags: 2 (pMgrAutoPoll) =
; this is the poll, 3 (pMgrSRQ) = a device asked for service, 4 = no device sent data.
;
; In:    the interrupt of the power chip, with bit 0 of the cause
; Out:   none
; Uses:  D0-D3, A0-A3, and what the ADB completion routine changes. Lvl1VIAInt saves D0-D3 and A0-A3
;---------------------------------------------------------------------------------------------------
FDBShiftInt:
        SUBA.W    #pmBlkSize+8,SP               ; the parameter block, and 12 bytes for the reply
        LEA       pmData(SP),A0
        MOVE.L    A0,pmRBuffer(SP)
        MOVE.L    A0,pmSBuffer(SP)
        CLR.W     pmLength(SP)
        MOVE.W    #readADB,(SP)
        MOVEA.L   SP,A0
        _PMgrOp
        BEQ.S     FDBShiftInt.gotReply
        ADDA.W    #pmBlkSize+8,SP               ; an error of the chip: it keeps the reply, and interrupts again at the next tick
        RTS
FDBShiftInt.gotReply:
        MOVEA.L   ADBBase,A3
        MOVEA.L   pmRBuffer(A0),A0
        MOVE.B    (A0)+,fDBCmd(A3)
        MOVE.B    (A0)+,fDBAuFlag(A3)
        MOVE.B    (A0)+,adbIndex(A3)            ; the number of data bytes
        BEQ.S     FDBShiftInt.noData
        MOVEQ     #0,D1
        MOVE.B    adbIndex(A3),D1
        SUBQ.W    #1,D1
        MOVEA.L   adbBuff(A3),A2
FDBShiftInt.copy:
        MOVE.B    (A0)+,(A2)+                   ; the buffer of _ADBOp, or that of the manager
        DBF       D1,FDBShiftInt.copy
FDBShiftInt.noData:
        ADDA.W    #pmBlkSize+8,SP
        BRA.W     ADBReplyDone
ADBScanNext:
        ; The next step of the scan for a service request: send Talk register 0 to the next device
        ; in the table. ADBReplyDone comes here until a device has data.
        MOVEQ     #0,D1
        MOVE.B    devTOffset(A3),D1
        CMPI.W    #startCQ,D1                   ; the queue starts at the end of the table
        BGE.S     FDBShiftInt.scanEnd           ; end of the table
        MOVE.B    fDBAddr(A3,D1.W),D0
        BEQ.S     FDBShiftInt.scanEnd           ; end of the entries
        LSL.B     #4,D0                         ; the address is in the high 4 bits of a command
        ORI.W     #talkCmd,D0
        BSET      #adbSrqScan,fDBFlag(A3)
        BCLR      #adbAutoPoll,fDBFlag(A3)
        MOVE.B    D0,fDBCmd(A3)
        CLR.B     fDBCnt(A3)
        CLR.B     fDBAuFlag(A3)                 ; not a poll: the power chip sends it one time
        LEA       fDBPBuff(A3),A0
        MOVE.L    A0,adbBuff(A3)
        MOVE.L    fDBCRA(A3,D1.W),adbComp(A3)   ; the driver of the device gets the data
        MOVE.L    fDBOpData(A3,D1.W),adbData(A3)
        BSR.W     ADBSendCmd
        ADDI.W    #fRecSize,D1
        MOVE.B    D1,devTOffset(A3)             ; the next device
        RTS
        ; No device had data. The flag goes to 0 and to 1 again: the scan starts again at the first
        ; device. Only data from a device or a command of _ADBOp ends the scan.
FDBShiftInt.scanEnd:
        BCLR      #adbSrqScan,fDBFlag(A3)
        NOP
ADBScanFirst:
        ; Start the scan with the first device of the table.
        BSET      #adbSrqScan,fDBFlag(A3)
        BCLR      #adbAutoPoll,fDBFlag(A3)
        MOVE.B    fDBAddr(A3),D0
        LSL.B     #4,D0
        ORI.W     #talkCmd,D0
        MOVE.B    D0,fDBCmd(A3)
        LEA       fDBPBuff(A3),A0
        MOVE.L    A0,adbBuff(A3)
        CLR.B     fDBCnt(A3)
        CLR.B     fDBAuFlag(A3)
        MOVE.L    fDBCRA(A3),adbComp(A3)
        MOVE.L    fDBOpData(A3),adbData(A3)
        MOVE.B    #fRecSize,devTOffset(A3)      ; the next device is entry 1
        BSR.W     ADBSendCmd
        RTS

;---------------------------------------------------------------------------------------------------
; ADBPollDevice                                                                             $005768
;
; Starts the poll of one device: the device that the last command used. The power chip sends Talk
; register 0 to this device again and again. It makes an interrupt when the device has data, or when
; a different device needs a poll. If the device is not in the table, the routine polls the mouse.
; But after a command to address 0, for example a Reset, it polls address 0 (see FindFDBInfo). A
; device without a driver gets the poll too: its data goes away (Technical Note 206).
;
; In:    A3.L  the ADB variables. fDBCmd is the last command
; Uses:  D0, D1, A0, A1
; Name:  ours
;---------------------------------------------------------------------------------------------------
ADBPollDevice:
        BSET      #adbAutoPoll,fDBFlag(A3)
        BCLR      #adbSrqScan,fDBFlag(A3)
        CLR.B     fDBCnt(A3)
ADBStartPoll:
        ; The routine keeps a copy of the poll command in pollBuff, pollCnt, pollComp, pollData and
        ; pollCmd.
        ; No other instruction of this module uses it. In the older machines, it is for a poll that
        ; must start again.
        MOVE.B    #1<<pMgrAutoPoll,fDBAuFlag(A3)
        LEA       fDBPBuff(A3),A0
        MOVE.L    A0,pollBuff(A3)
        MOVE.L    A0,adbBuff(A3)
        MOVE.B    fDBCnt(A3),pollCnt(A3)
        MOVE.B    fDBCmd(A3),D0
        ANDI.B    #$F0,D0
        LSR.B     #4,D0                         ; D0 = the address of the device
        JSR       FindFDBInfo(PC)               ; A1 = its entry in the device table
        BEQ.S     ADBPollDevice.found
        MOVE.B    #mouseAddr,D0                 ; not in the table: use the mouse
        MOVE.B    #(mouseAddr<<4)+talkCmd,fDBCmd(A3)
        JSR       FindFDBInfo(PC)               ; if there is no mouse, A1 is the first free entry. It has no driver
ADBPollDevice.found:
        MOVEA.L   fDBCRA(A1),A0
        MOVE.L    A0,pollComp(A3)
        MOVE.L    A0,adbComp(A3)
        MOVEA.L   fDBOpData(A1),A0
        MOVE.L    A0,pollData(A3)
        MOVE.L    A0,adbData(A3)
        MOVE.B    fDBCmd(A3),D0
        ANDI.B    #$F0,D0
        ORI.B     #talkCmd,D0                   ; Talk register 0
        MOVE.B    D0,fDBCmd(A3)
        MOVE.B    D0,pollCmd(A3)
        BSR.W     ADBSendCmd
        RTS

;---------------------------------------------------------------------------------------------------
; ADBOp                                                                                     $0057E0
;
; The trap _ADBOp. It sends a command to an ADB device and returns before the command is complete.
; Then the interrupt handler calls the completion routine of the caller, also if a Talk command gets
; no data. If the ADB is busy, the command goes into a queue with space for 8 commands. The routine
; does not examine the pointers. If dataBuffPtr is 0, the length of the data goes to memory address
; 0. If no device answers a Talk command, the length byte of the buffer becomes 0, and no data goes
; into the buffer. Without a completion routine, the length byte does not change.
;
; In:    D0.B  the command: device address * 16 + type and register
;        A0.L  an ADBOpBlock: data buffer, completion routine, data area
; Out:   D0.L  0, or -1 (qErr) if the queue is full
; Uses:  D0
; Doc:   Inside Macintosh: Devices (1994), pages 5-40 to 5-42
;---------------------------------------------------------------------------------------------------
ADBOp:
        MOVEM.L   A0-A4,-(SP)
        MOVEA.L   opServiceRtPtr(A0),A1
        MOVEA.L   opDataAreaPtr(A0),A2
        MOVEA.L   (A0),A0                       ; the buffer starts with a length byte (dataBuffPtr)
        BRA.S     ADBOpCommon

;---------------------------------------------------------------------------------------------------
; ADBRunOp                                                                                  $0057F0
;
; Sends a command from the queue. It is the same code as for _ADBOp, but the parameters are in
; registers. If the ADB is busy with a command, the new one goes into the queue. A poll does not
; make the
; ADB busy: the new command goes to the power chip immediately.
;
; In:    D0.B  the command
;        A0.L  the data buffer, with a length byte at its start
;        A1.L  the completion routine
;        A2.L  the data area for that routine
; Out:   D0.L  0, or -1 if the queue is full. There is no error if the power chip does not accept
;              the command
; Uses:  D0
; Name:  ours
;---------------------------------------------------------------------------------------------------
ADBRunOp:
        MOVEM.L   A0-A4,-(SP)
ADBOpCommon:
        MOVEA.L   ADBBase,A3
        BSET      #adbBusy,fDBFlag(A3)          ; the ADB is busy from here
        BEQ.S     ADBRunOp.sendNow
        BTST      #adbQFull,fDBFlag(A3)
        BEQ.S     ADBRunOp.enqueue
        MOVEQ     #qErr,D0                      ; the queue is full
        BRA.S     ADBRunOp.done
ADBRunOp.enqueue:
        BSR.W     ADBEnqueue
        MOVEQ     #0,D0
        BRA.S     ADBRunOp.done
        ; The interrupt of the power chip is off while the variables change. PMGROP finds it off,
        ; and does not set it to on again.
ADBRunOp.sendNow:
        MOVEA.L   VIA,A4
        MOVE.B    #1<<ifCB1,vIER(A4)
        BCLR      #adbAutoPoll,fDBFlag(A3)
        CLR.B     fDBAuFlag(A3)                 ; not a poll
        MOVE.B    D0,fDBCmd(A3)
        MOVE.B    (A0)+,fDBCnt(A3)              ; the length byte, then the data
        ANDI.B    #$C,D0
        CMPI.B    #listenCmd,D0
        BEQ.S     ADBRunOp.listen
        CLR.B     fDBCnt(A3)                    ; only a Listen sends data
ADBRunOp.listen:
        MOVE.L    A0,adbBuff(A3)
        MOVE.L    A1,adbComp(A3)
        MOVE.L    A2,adbData(A3)
        BSR.W     ADBSendCmd
        MOVE.B    #(1<<ifIRQ)+(1<<ifCB1),vIER(A4)
        MOVEQ     #0,D0
ADBRunOp.done:
        MOVEM.L   (SP)+,A0-A4
        RTS

;---------------------------------------------------------------------------------------------------
; ADBCallDone                                                                               $00585C
;
; Calls the completion routine of the command that is complete. For a poll, this is the driver of
; the device. First the routine puts the number of data bytes into the length byte, which is before
; the data. The number comes from the power chip. It is 0 if no device sent data for a Talk command.
; A completion routine is activity: the idle state must wait again.
;
; In:    A3 is not an input. The routine gets the ADB variables from ADBBase
; Out:   the completion routine gets: D0.B the command, A0 the buffer, A1 the routine, A2 its data
;        area
; Uses:  none, and what the ADB completion routine changes, but not D0 and A0-A3
; Name:  ours. RequestDone of Apple (ADBMgr.a:547) has other code
;---------------------------------------------------------------------------------------------------
ADBCallDone:
        MOVEM.L   D0/A0-A3,-(SP)
        _IdleUpdate
        MOVEA.L   ADBBase,A3
        MOVE.L    adbComp(A3),D0
        BEQ.S     ADBCallDone.none              ; there is no routine
        MOVEA.L   D0,A1
        MOVEA.L   adbBuff(A3),A0
        MOVE.B    -(A0),D0                      ; only to subtract 1 from A0: the value of D0 has no use
        MOVE.B    adbIndex(A3),D0
        MOVE.B    D0,(A0)                       ; the length byte
        MOVE.B    fDBCmd(A3),D0
        MOVEA.L   adbData(A3),A2
        JSR       (A1)
ADBCallDone.none:
        MOVEM.L   (SP)+,D0/A0-A3
        RTS

;---------------------------------------------------------------------------------------------------
; ADBSendCmd                                                                                $00588A
;
; Sends the command in the ADB variables to the power chip, which sends it to the device. The
; message has the ADB command, the flags, the number of data bytes, and the data: at most 3 + 8
; bytes. The code does not test the number: byte 10 of the data overwrites the return address. A
; Listen with more than 6 data bytes gives incorrect bytes 7 and 8 at the device (Technical Note
; 206). This routine and PMGROP send all 8 bytes to the power chip, thus the cause is in the program
; of the chip. Its buffer has only 8 bytes, and the address of the buffer comes after them. Data
; byte 6 overwrites this address. Bytes 7 and 8 then go to a different address in the chip, and can
; change its parameter RAM or its clock. The device gets 0 and the state of the battery. System
; 6.0.8 has a patch of _PMgrOp for this fault. If the message has more than 9 bytes, the patch does
; not send this command: it writes the message into the RAM of the power chip, with 3 commands $E0
; (writePmgrRAM).
;
; Name:  ours. PMgrStartReq of Apple (ADBPrimitives.a:609) has other code
; In:    A3.L  the ADB variables: fDBCmd, fDBAuFlag, fDBCnt, and adbBuff for the data
; Out:   none. An error of the chip is lost
; Uses:  D0, A0, A1
;---------------------------------------------------------------------------------------------------
ADBSendCmd:
        BCLR      #adbPmScan,fDBAuFlag(A3)
        BTST      #fDBInit,fDBFlag(A3)
        BEQ.S     ADBSendCmd.notInit
        BSET      #adbPmScan,fDBAuFlag(A3)
ADBSendCmd.notInit:
        SUBA.W    #pmBlkSize+8,SP               ; the parameter block, and 12 bytes for the message
        MOVEQ     #0,D0
        MOVE.B    fDBCmd(A3),pmData(SP)
        MOVE.B    fDBAuFlag(A3),pmData+1(SP)
        MOVE.B    fDBCnt(A3),D0
        MOVE.B    D0,pmData+2(SP)
        BEQ.S     ADBSendCmd.noData
        SUBQ.W    #1,D0
        LEA       pmData+3(SP),A0
        MOVEA.L   adbBuff(A3),A1
ADBSendCmd.copy:
        MOVE.B    (A1)+,(A0)+
        DBF       D0,ADBSendCmd.copy
ADBSendCmd.noData:
        LEA       pmData(SP),A0
        MOVE.L    A0,pmRBuffer(SP)
        MOVE.L    A0,pmSBuffer(SP)
        MOVEQ     #0,D0
        MOVE.B    fDBCnt(A3),D0
        ADDQ.W    #3,D0
        MOVE.W    D0,pmLength(SP)               ; the data and the 3 bytes before it
        MOVE.W    #pMgrADB,(SP)
        MOVEA.L   SP,A0
        _PMgrOp
        ADDA.W    #pmBlkSize+8,SP
        RTS

;---------------------------------------------------------------------------------------------------
; ADBEnqueue                                                                                $0058F0
;
; Adds a command at the end of the command queue. The queue is a ring of 8 entries. If the queue is
; full, the routine only returns. There is an error in this code and in ADBDequeue: no code clears
; the flag adbQFull. After the queue is full for the first time, it accepts no more commands until
; _ADBReInit. Then _ADBOp gives -1 each time that the ADB is busy. The interrupts are off while the
; queue changes. In the SE and the Mac II they are on here.
;
; In:    D0.B  the command
;        A0.L  the data buffer, with its length byte
;        A1.L  the completion routine
;        A2.L  the data area for that routine
;        A3.L  the ADB variables
; Uses:  none
; Name:  ours
;---------------------------------------------------------------------------------------------------
ADBEnqueue:
        MOVE.L    A4,-(SP)
        BTST      #adbQFull,fDBFlag(A3)
        BNE.S     ADBEnqueue.done               ; no space
        MOVE.W    SR,-(SP)
        ORI.W     #hiIntMask,SR
        BCLR      #fDBQEmpty,fDBFlag(A3)
        MOVEA.L   fQEntPtr(A3),A4
        MOVE.B    D0,(A4)                       ; fQCmd, offset 0
        MOVE.L    A0,fQBuff(A4)
        MOVE.L    A1,fQComp(A4)
        MOVE.L    A2,fQData(A4)
        ADDA.W    #fQSize,A4
        CMPA.L    fQEndPtr(A3),A4
        BLT.S     ADBEnqueue.noWrap
        MOVEA.L   fQBegPtr(A3),A4               ; go back to the start of the ring
ADBEnqueue.noWrap:
        CMPA.L    fQHeadPtr(A3),A4
        BNE.S     ADBEnqueue.notFull
        BSET      #adbQFull,fDBFlag(A3)         ; the next free entry is the first used one: full
ADBEnqueue.notFull:
        MOVE.L    A4,fQEntPtr(A3)
        MOVE.W    (SP)+,SR
ADBEnqueue.done:
        MOVEA.L   (SP)+,A4
        RTS

;---------------------------------------------------------------------------------------------------
; ADBDequeue                                                                                $00593C
;
; Removes the first command from the command queue. If the queue is empty, the routine only returns.
; It does not clear the flag adbQFull (see ADBEnqueue).
;
; In:    A3.L  the ADB variables
; Out:   D0.B  the command
;        A0.L  the data buffer, with its length byte
;        A1.L  the completion routine
;        A2.L  the data area for that routine
; Uses:  D0, A0-A2
; Name:  ours
;---------------------------------------------------------------------------------------------------
ADBDequeue:
        MOVE.L    A4,-(SP)
        BTST      #fDBQEmpty,fDBFlag(A3)
        BNE.S     ADBDequeue.done
        MOVE.W    SR,-(SP)
        ORI.W     #hiIntMask,SR
        MOVEA.L   fQHeadPtr(A3),A4
        MOVE.B    (A4),D0                       ; fQCmd, offset 0
        MOVEA.L   fQBuff(A4),A0
        MOVEA.L   fQComp(A4),A1
        MOVEA.L   fQData(A4),A2
        ADDA.W    #fQSize,A4
        CMPA.L    fQEndPtr(A3),A4
        BLT.S     ADBDequeue.noWrap
        MOVEA.L   fQBegPtr(A3),A4               ; go back to the start of the ring
ADBDequeue.noWrap:
        CMPA.L    fQEntPtr(A3),A4
        BNE.S     ADBDequeue.notEmpty
        BSET      #fDBQEmpty,fDBFlag(A3)        ; no more entries. The flag adbQFull does not change
ADBDequeue.notEmpty:
        MOVE.L    A4,fQHeadPtr(A3)
        MOVE.W    (SP)+,SR
ADBDequeue.done:
        MOVEA.L   (SP)+,A4
        RTS

;---------------------------------------------------------------------------------------------------
; MouseDrvr                                                                                 $005982
;
; The driver of the mouse. ADBCallDone calls it when the mouse sent data. If the button changed, the
; driver puts an event in the event queue, but not in the tick of the last change. It adds the
; movement to MTemp. The cursor task then moves the cursor.
;
; In:    A3.L  the ADB variables. The data is in fDBPBuff:
;              byte 0: bit 7 = 0 if the button is down, bits 0-6 = vertical movement
;              byte 1: bits 0-6 = horizontal movement
; Out:   MTemp, MBState and MBTicks have the new values
; Uses:  D0-D2, A0
; Name:  Apple, ADBMgrPatch.a:1152. The code there is different
;---------------------------------------------------------------------------------------------------
MouseDrvr:
        MOVEQ     #mButDwnEvt,D0
        MOVE.B    fDBPBuff(A3),D2
        BPL.S     MouseDrvr.compare             ; bit 7 is 0: the button is down
        MOVEQ     #mButUpEvt,D0
MouseDrvr.compare:
        MOVE.B    MBState,D1
        EOR.B     D2,D1                         ; bit 7 is 1 if the button changed
        BPL.S     MouseDrvr.ButtonDone          ; no change
        ; When the button moves, its contact can open and close many times. Thus the driver ignores
        ; a change in the same tick as the last change.
        ; But if the button went up in that tick, the system does not know it until the next data
        ; comes. The button stays down until the mouse moves. A subsequent source of Apple has a
        ; correction (ADBMgr.a:100-105).
        MOVE.L    Ticks,D1
        SUB.L     MBTicks,D1
        CMPI.L    #1,D1
        BLT.S     MouseDrvr.ButtonDone          ; the last change was in this tick
        ADD.L     D1,RndSeed                    ; the time between clicks is a good random number
        MOVE.L    Ticks,MBTicks
        ANDI.B    #$80,D2
        MOVE.B    D2,MBState                    ; bit 7 = 0: the button is down
        MOVEA.L   D0,A0                         ; the event number
        MOVEQ     #0,D0                         ; the message of a mouse event is 0
        _PostEvent
MouseDrvr.ButtonDone:
        MOVEQ     #$7F,D0
        AND.B     fDBPBuff(A3),D0
        ADD.B     D0,D0                         ; move the sign from bit 6 to bit 7
        ASR.B     #1,D0
        EXT.W     D0
        BEQ.S     MouseDrvr.virtDone            ; no movement
        ADD.W     D0,MTemp
        MOVE.B    CrsrCouple,CrsrNew            ; tell the cursor task that the mouse moved
MouseDrvr.virtDone:
        MOVEQ     #$7F,D0
        AND.B     fDBByte1(A3),D0
        ADD.B     D0,D0                         ; the same for the sign
        ASR.B     #1,D0
        EXT.W     D0
        BEQ.S     MouseDrvr.horizDone           ; no movement
        ADD.W     D0,MTemp+2
        MOVE.B    CrsrCouple,CrsrNew
MouseDrvr.horizDone:
        RTS

;---------------------------------------------------------------------------------------------------
; KbdDrvr                                                                                   $0059EE
;
; The driver of a keyboard. ADBCallDone calls it when a keyboard sent data: 2 key codes of one byte
; each. The routine processes each code with KeyIn.
;
; In:    D0.B  the ADB command that is complete. Its high 4 bits are the address
;        A0.L  the buffer: a length byte, then the 2 key codes
;        A2.L  the keyboard data (see KbdInstall), or 0
; Uses:  D0-D3, A0, A1
; Apple: OS/ADBMgr/ADBMgr.a:1266-1287
;---------------------------------------------------------------------------------------------------
KbdDrvr:
        MOVE.L    A2,D3
        BEQ.W     KbdDone                       ; no keyboard data: ignore the keys
        ; Put the data about the keyboard into D3: type, first address, current address, and a byte
        ; for the key code.
        MOVEA.L   A0,A1
        LSR.W     #4,D0
        MOVEQ     #$F,D1
        AND.L     D1,D0
        MOVE.L    D0,D3                         ; the current address
        LEA       -$A(SP),SP                    ; an ADBDataBlock on the stack
        MOVEA.L   SP,A0
        _GetADBInfo                             ; the type and the first address are in the first 2 bytes
        ROR.L     #8,D3                         ; the address goes to the high byte
        MOVE.W    (SP)+,D3
        ADDQ.L    #8,SP                         ; remove the pointers to the driver and its data
        SWAP      D3
        MOVE.B    1(A1),D0                      ; key code 1
        MOVE.B    2(A1),-(SP)                   ; key code 2
        BSR.S     KeyIn                         ; process key code 1
        MOVE.B    (SP)+,D0                      ; continue with key code 2 in KeyIn

;---------------------------------------------------------------------------------------------------
; KeyIn                                                                                     $005A1A
;
; Processes one key code from a keyboard. It converts the hardware code to a virtual key code with
; the KMAP, and records the key in the key maps. Then KeyTrans gives the characters, and the routine
; makes an event for each.
;
; In:    D0.B  the key code of the keyboard: bit 7 = 1 if the key went up, $FF = no key
;        D3.L  type, first address, current address, 0 (one byte each)
;        A2.L  the keyboard data
; Out:   KeyMap, KbdType and KbdLast are for this keyboard
; Uses:  D0-D3, A0, A1
; Apple: OS/ADBMgr/ADBMgr.a:1300-1372, KeyIn
; Name:  Apple, ADBMgr.a:1300
;---------------------------------------------------------------------------------------------------
KeyIn:
        CMPI.B    #$FF,D0
        BEQ.W     KbdDone                       ; no key
        CLR.W     KeyLast                       ; stop the autoKey events of the last key
        CLR.W     HiKeyLast
        MOVEQ     #$7F,D1
        AND.B     D0,D1                         ; D1 = the code without the up/down bit
        MOVEA.L   (A2),A1                       ; the KMAP
        MOVE.B    KMstart(A1,D1.W),D3           ; D3 = the virtual key code
        BPL.S     NoExcept                      ; bit 7 is 0: a usual key
        ; The KMAP has an exception for this key. Its entries are: the key code with the up/down
        ; bit, an ADB command, and a Pascal string for the command. An exception can set a light of
        ; the keyboard to on. KMAP 0, which KbdInstall installs, has no exceptions.
        BCLR      #7,D3
        LEA       KMnumEx(A1),A0
        MOVE.W    (A0)+,D2
        BEQ.S     NoExcept                      ; the list is empty
        SUBQ.W    #1,D2
KeyIn.ExLoop:
        CMP.B     (A0)+,D0
        BEQ.W     FoundEx                       ; this is the entry
        MOVE.B    1(A0),D1                      ; the length of the string
        LEA       2(A0,D1.W),A0                 ; the next entry
        DBF       D2,KeyIn.ExLoop
NoExcept:
        MOVEQ     #0,D2
        MOVE.B    D3,D2
        LSR.W     #3,D2                         ; D2 = the byte that has the bit of this key
        TST.B     D0
        BMI.S     KeyIn.KeyUp                   ; the key went up
        BSET      D3,KeyBits(A2,D2.W)
        BRA.S     KeyIn.Hammer
KeyIn.KeyUp:
        BCLR      D3,KeyBits(A2,D2.W)
        BSET      #7,D3                         ; the event must have the up/down bit
        ; There is one KeyMap in low memory. With 2 keyboards, it shows the keys of the keyboard
        ; that sent data last.
KeyIn.Hammer:
        MOVEM.L   KeyBits(A2),D0-D2/A0
        MOVEM.L   D0-D2/A0,KeyMap
        MOVE.L    D3,D0
        LSR.L     #8,D0
        MOVE.B    D0,KbdLast                    ; the address of the keyboard
        SWAP      D0
        MOVE.B    D0,KbdType                    ; the type of the keyboard that sent data last
        ; The virtual codes $37-$3E are the modifier keys. A rotation of their word by one bit gives
        ; the modifier byte of an event.
        MOVE.W    KeyBits+6(A2),D0
        ROL.W     #1,D0
        SUBQ.L    #4,SP                         ; space for the 2 characters
        MOVE.L    KCHRPtr(A2),-(SP)
        MOVE.W    D3,-(SP)                      ; the key code
        MOVE.B    D0,(SP)                       ; the modifiers, in the high byte of the same word
        PEA       DeadKey(A2)
        _KeyTrans
        MOVE.W    (SP)+,D0                      ; character 1: the accent of a dead key that has no pair
        BEQ.S     KeyIn.NextWord                ; none
        BSR.S     PostIt
KeyIn.NextWord:
        MOVE.W    (SP)+,D0                      ; character 2
        BEQ.S     KbdDone                       ; none. If there is one, continue in PostIt

;---------------------------------------------------------------------------------------------------
; PostIt                                                                                    $005AA8
;
; Puts a key-down or key-up event in the event queue. For a key-down event it also keeps the message
; and the time. OSEventAvail uses them to make the autoKey events.
;
; In:    D0.W  the character
;        D3.W  high byte: address of the keyboard. Low byte: virtual key code, with bit 7 = 1 for
;              key up
; Out:   for key down, the event message: HiKeyLast.W has the high byte of the character and the
;        address of the keyboard, KeyLast.W has the key code and the low byte of the character
; Uses:  D0, D1, A0
; Apple: OS/ADBMgr/ADBMgr.a:1389-1412, PostIt, and 1416-1490, FoundEx
; Name:  Apple, ADBMgr.a:1389
;---------------------------------------------------------------------------------------------------
PostIt:
        ROR.W     #8,D0                         ; make the message: move the 2 bytes of the character apart
        SWAP      D0
        MOVE.W    D3,D0
        ROL.L     #8,D0                         ; each byte is in its correct position
        TST.B     D3
        BMI.S     PostIt.PostKeyUp              ; key up
        MOVE.L    Ticks,D1
        MOVE.L    D1,KeyTime                    ; the time when the key went down
        MOVE.L    D1,KeyRepTime                 ; the time of the last auto-key event
        MOVE.W    D0,KeyLast                    ; the low word of the message
        SWAP      D0
        MOVE.W    D0,HiKeyLast                  ; the high word. The message is not 0, and this starts the autoKey events
        SWAP      D0                            ; the full message for the event
        MOVEA.W   #keyDwnEvt,A0
        _PostEvent
KbdDone:
        RTS
PostIt.PostKeyUp:
        MOVEA.W   #keyUpEvt,A0
        BCLR      #15,D0                        ; the message has no up/down bit
        _PostEvent
        RTS
FoundEx:
        ; KeyIn comes here for a key with an exception. A0 is at the ADB command of the entry.
        MOVE.B    (A0)+,D1                      ; D1 = the command, without an address
        BPL.S     PostIt.notXORKey              ; bit 7 is 0: use the key as it is
        ; If bit 7 is 1, the code must change the state of the key, and must not use the state in
        ; the data. But the code has an error. For a key that is up, SEQ makes $FF, and $FF is also
        ; the value for key up. Thus the state stays the same. Apple's 1994 source has the same
        ; instructions.
        MOVEQ     #0,D2
        MOVE.B    D3,D2
        LSR.W     #3,D2
        BTST      D3,KeyBits(A2,D2.W)
        SEQ       D0                            ; D0 = $FF if the key is up
PostIt.notXORKey:
        MOVEQ     #$F,D2
        AND.B     D1,D2
        BEQ.S     KbdDone                       ; command 0 (Reset): ignore the key
        TST.B     KNoADBOp(A2)
        BNE.W     NoExcept                      ; no commands to this keyboard: process the key
        ; Make an ADBOpBlock on the stack: buffer, completion routine, data area. A Talk command
        ; reads a register, and KbdListen then changes bits in it and writes it back.
        MOVEM.L   D0/A1,-(SP)
        MOVE.L    A0,-(SP)                      ; opDataAreaPtr: the string, a mask of the bits
        CMPI.B    #talkCmd,D2
        BGE.S     PostIt.kbdTalk                ; it is a Talk command
        PEA       KbdBufFree(PC)                ; Listen: opServiceRtPtr only makes the buffer free
        BRA.S     PostIt.kbdBufAlloc
PostIt.kbdTalk:
        PEA       KbdListen(PC)
PostIt.kbdBufAlloc:
        LEA       KNumBufs(A2),A1
        MOVE.B    (A1)+,D1
        BEQ.S     PostIt.kNoBufAvail            ; no buffers
        SUBQ.W    #1,D1
PostIt.kBufLoop:
        TST.B     (A1)+
        BEQ.S     PostIt.kGotABuf               ; this buffer is free
        LEA       KBufLen-1(A1),A1
        DBF       D1,PostIt.kBufLoop
        BRA.S     PostIt.kNoBufAvail            ; all buffers are busy: process the key without the command
PostIt.kGotABuf:
        MOVE.B    D0,kbufBusy-kbufString(A1)    ; bit 7 tells KbdListen that the key is up
        BSET      #1,kbufBusy-kbufString(A1)    ; the byte must not be 0
        MOVE.L    A1,-(SP)                      ; dataBuffPtr
        MOVE.B    (A0),D1                       ; the length of the string
        CMPI.B    #8,D1
        BLS.S     PostIt.kStrCopyLoop           ; not more than the buffer can contain
        MOVEQ     #8,D1
PostIt.kStrCopyLoop:
        MOVE.B    (A0)+,(A1)+                   ; the length byte and the data
        DBF       D1,PostIt.kStrCopyLoop
        MOVE.W    D3,D0
        CLR.B     D0                            ; the address of the keyboard, from D3
        LSR.W     #4,D0                         ; the address is in the high 4 bits of a command
        OR.B      D2,D0
        MOVEA.L   SP,A0
        _ADBOp
        BNE.S     PostIt.kOpFailed              ; the queue is full
        ADDQ.L    #4,SP                         ; remove dataBuffPtr
PostIt.kNoBufAvail:
        ADDQ.L    #8,SP                         ; remove the other 2 pointers
        MOVEM.L   (SP)+,D0/A1
        BRA.W     NoExcept                      ; process the key as usual
PostIt.kOpFailed:
        MOVEA.L   (SP)+,A1
        CLR.B     kbufBusy-kbufString(A1)       ; the buffer is free again
        BRA.S     PostIt.kNoBufAvail

;---------------------------------------------------------------------------------------------------
; KbdListen                                                                                 $005B6A
;
; Changes some bits of a register in the keyboard, for example the bits of its lights. It is the
; completion routine of a Talk command that read the register. The routine changes the data in the
; same buffer, and sends it back with a Listen command. There is an error at the end. The routine
; must make the buffer free if ADBOp did not accept the command. But it makes the buffer free when
; ADBOp accepted the command. After an error the buffer stays busy, and a keyboard has only 2 of
; them.
;
; In:    D0.B  the Talk command
;        A0.L  the buffer: length byte and data. The busy byte before it has bit 7 = 1 if the key
;              went up
;        A2.L  the mask: length byte and data. Each 1 is a bit that changes
; Uses:  D0-D2, A0-A2
; Apple: OS/ADBMgr/ADBMgr.a:1508-1550
;---------------------------------------------------------------------------------------------------
KbdListen:
        MOVEA.L   A0,A1
        MOVEQ     #0,D1
        MOVE.B    (A1)+,D1
        MOVE.B    (A2)+,D2
        CMP.B     D2,D1                         ; use the smaller length
        BLS.S     KbdListen.notSmall
        MOVE.B    D2,D1
KbdListen.notSmall:
        TST.B     kbufBusy-kbufString(A0)
        BPL.S     KbdListen.endClrLoop          ; key down: clear the bits
        BRA.S     KbdListen.endSetLoop          ; key up: set the bits
KbdListen.setLoop:
        MOVE.B    (A2)+,D2
        OR.B      D2,(A1)+
KbdListen.endSetLoop:
        DBF       D1,KbdListen.setLoop
        BRA.S     KbdListen.kLoopDone
KbdListen.clrLoop:
        MOVE.B    (A2)+,D2
        NOT.B     D2
        AND.B     D2,(A1)+
KbdListen.endClrLoop:
        DBF       D1,KbdListen.clrLoop
KbdListen.kLoopDone:
        CLR.L     -(SP)                         ; no data area
        PEA       KbdBufFree(PC)                ; after the command, the buffer is free
        MOVE.L    A0,-(SP)                      ; the same buffer
        MOVEA.L   SP,A0
        BCLR      #2,D0                         ; change Talk to Listen, for the same register
        _ADBOp
        BNE.S     KbdListen.kLSuccess           ; an error: the buffer stays busy. The branch must be a BEQ
        MOVEA.L   (SP),A0
        CLR.B     kbufBusy-kbufString(A0)       ; the buffer is free. Its data is out, if the command did not go into the queue
KbdListen.kLSuccess:
        LEA       $C(SP),SP                     ; remove the ADBOpBlock
        RTS

;---------------------------------------------------------------------------------------------------
; KbdBufFree                                                                                $005BB2
;
; Makes a command buffer of a keyboard free. It is the completion routine of the last command that
; uses the buffer.
;
; In:    A0.L  the buffer. Its busy byte is before it
; Uses:  none
; Apple: OS/ADBMgr/ADBMgr.a:1569-1571
; Name:  Apple, ADBMgr.a:1569
;---------------------------------------------------------------------------------------------------
KbdBufFree:
        CLR.B     kbufBusy-kbufString(A0)
        RTS

;---------------------------------------------------------------------------------------------------
; ADBREINIT                                                                                 $005BB8
;
; The trap _ADBReInit ($A07B): finds all devices on the ADB again, and starts their drivers. It
; calls the routine in JADBProc before this work with D0 = 0 and after it with D0 = 1. The routine
; of the ROM is ADBPROC. A program can put a different one before it. The user loses the keyboard
; layout: each keyboard gets the one of the United States (Technical Note 206).
;
; Out:   the device table is new
; Uses:  D0-D2, A0, A1, SR (the interrupt mask becomes 0) and what the routine in JADBProc and the
;        code of the ADBS resources change
; Apple: OS/ADBMgr/ADBMgr.a:609-622
; Doc:   Inside Macintosh V, pages 367-368 (jADBProc)
;---------------------------------------------------------------------------------------------------
ADBREINIT:
        MOVEA.L   JADBProc,A0
        MOVEQ     #0,D0                         ; before
        JSR       (A0)
        JSR       ADBReinit(PC)
        MOVEA.L   JADBProc,A0
        MOVEQ     #1,D0                         ; after
        JSR       (A0)
        RTS

;---------------------------------------------------------------------------------------------------
; ADBReinit                                                                                 $005BCE
;
; The work of the trap _ADBReInit, whose entry is ADBREINIT. It clears the ADB variables, finds all
; devices again, and starts the drivers from the ADBS resources again. ADBPROC released the data of
; the keyboards before this. The routine clears the variables with interrupts enabled, and it
; returns with an interrupt mask of 0.
;
; In:    ADBBase  the ADB variables
; Out:   the device table is new
; Uses:  SR, and what the code of the ADBS resources and ResErrProc change, but not D0-D4 and
;        A0-A3
; Apple: OS/ADBMgr/ADBMgr.a:609-622. There, one routine does this work and that of ADBREINIT
; Doc:   Inside Macintosh: Devices (1994), pages 5-39 and 5-40
;---------------------------------------------------------------------------------------------------
ADBReinit:
        MOVEM.L   D0-D4/A0-A3,-(SP)
        MOVEA.L   ADBBase,A3
        MOVE.W    #$5B,D0                       ; 92 longs: the table, the queue and the variables
        MOVEA.L   A3,A0
ADBReinit.clear:
        CLR.L     (A0)+
        DBF       D0,ADBReinit.clear
        BSR.W     ADBReInitCore
        BSR.S     InitADBDrvr
        MOVEM.L   (SP)+,D0-D4/A0-A3
        RTS

;---------------------------------------------------------------------------------------------------
; InitADBDrvr                                                                               $005BEE
;
; Starts the drivers of the ADB devices from the ADBS resources. For each device, the routine
; looks for an ADBS resource with the first address of the device as its ID. The resource is code,
; and the routine calls it. That code installs its driver with SetADBInfo.
;
; In:    the device table
; Uses:  D0, D1, D3, D4, A0, and what the code of the ADBS resources and ResErrProc change
; Apple: OS/ADBMgr/ADBMgr.a:736-775
;---------------------------------------------------------------------------------------------------
InitADBDrvr:
        _CountADBs
        MOVE.W    D0,D3                         ; D3 = the number of devices
        BEQ.S     InitADBDrvr.DoneSrv           ; none
        MOVEQ     #1,D4                         ; D4 = the index, from 1
        LINK.W    A6,#-$C                       ; at -$C(A6) an ADBDataBlock, 10 bytes, and at -2(A6) the address
InitADBDrvr.FSrvLoop:
        LEA       -iadBlock(A6),A0              ; the next device
        MOVE.W    D4,D0
        _GetIndADB                              ; D0 = the current address
        MOVE.B    D0,-iadAddr(A6)
        BMI.S     InitADBDrvr.NextRec           ; not a correct index
        SUBQ.L    #4,SP
        MOVE.L    #'ADBS',-(SP)
        CLR.W     -(SP)
        MOVE.B    origADBAddr-iadBlock(A6),1(SP) ; the resource ID: the first address
        _GetResource
        MOVE.L    (SP),D1
        BNE.S     InitADBDrvr.found
        ADDQ.W    #4,SP                         ; no resource for this device
        BRA.S     InitADBDrvr.NextRec
InitADBDrvr.found:
        _DetachResource                         ; the handle is on the stack. The code must stay in memory
        MOVEA.L   D1,A0
        MOVE.L    (A0),D0
        AND.L     Lo3Bytes,D0                   ; remove the flags of the Memory Manager from the pointer
        MOVEA.L   D0,A0
        MOVE.B    -iadAddr(A6),D0               ; D0 = the current address
        MOVE.B    -iadBlock(A6),D1              ; D1 = the type (the handler ID)
        JSR       (A0)                          ; start the driver
InitADBDrvr.NextRec:
        ADDQ.W    #1,D4
        CMP.W     D4,D3
        BGE.S     InitADBDrvr.FSrvLoop
        UNLK      A6
InitADBDrvr.DoneSrv:
        RTS

;---------------------------------------------------------------------------------------------------
; ADBPROC                                                                                   $005C42
;
; The routine of the ROM in JADBProc. Before _ADBReInit it releases the data of each keyboard,
; because KbdInstall makes a new block. First it writes 0 as the data area of the device. Thus the
; driver does not use the block after its release.
;
; In:    D0.L  0 = before _ADBReInit, not 0 = after it
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: OS/ADBMgr/ADBMgr.a:646-683
;---------------------------------------------------------------------------------------------------
ADBPROC:
        TST.L     D0
        BNE.S     ADBPROC.DoneKRemove           ; after: no work
        _CountADBs
        MOVE.W    D0,D2                         ; D2 = the index, from the last device down
        BEQ.S     ADBPROC.DoneKRemove
        LINK.W    A6,#-iadBlock                 ; at -$C(A6) an ADBDataBlock, 10 bytes
        MOVEQ     #kbdAddr,D1
ADBPROC.KRemoveLoop:
        LEA       -iadBlock(A6),A0
        MOVE.W    D2,D0
        _GetIndADB                              ; D0 = the current address
        BMI.S     ADBPROC.NextRec
        CMP.B     origADBAddr-iadBlock(A6),D1   ; the first address: is it a keyboard?
        BNE.S     ADBPROC.NextRec
        MOVEA.L   dbDataAreaAddr-iadBlock(A6),A1 ; its data
        CLR.L     dbDataAreaAddr-iadBlock(A6)
        LEA       dbServiceRtPtr-iadBlock(A6),A0 ; the driver and the data area, as an ADBSetInfoBlock
        _SetADBInfo
        MOVEA.L   A1,A0
        _DisposPtr
ADBPROC.NextRec:
        SUBQ.W    #1,D2
        BGT.S     ADBPROC.KRemoveLoop
        UNLK      A6
ADBPROC.DoneKRemove:
        RTS

;---------------------------------------------------------------------------------------------------
; CountADBs                                                                                 $005C7C
;
; The trap _CountADBs. It gives the number of devices in the device table. The loop can examine 17
; entries, but the table has 16. With 16 devices, one at each address, the result is correct only if
; a byte of the command queue is 0.
;
; In:    none
; Out:   D0.W  the number of devices
; Uses:  D0, D1, A1
; Apple: OS/ADBMgr/ADBMgr.a:194-207
; Doc:   Inside Macintosh: Devices (1994), page 5-42
;---------------------------------------------------------------------------------------------------
CountADBs:
        MOVEQ     #numFDBAdr,D1
        MOVE.W    D1,D0
        MOVEA.L   ADBBase,A1
        BRA.S     CountADBs.FirstCount
CountADBs.CountADBLoop:
        ADDA.W    #fRecSize,A1
CountADBs.FirstCount:
        TST.B     fDBAddr(A1)                   ; address 0: the end of the entries
        DBEQ      D1,CountADBs.CountADBLoop
        SUB.W     D1,D0                         ; 16 minus the number of free entries
        RTS

;---------------------------------------------------------------------------------------------------
; GetIndADB                                                                                 $005C96
;
; The trap _GetIndADB. It gives the information about a device by its position in the device table.
;
; In:    D0.W  the index, from 1 to the result of CountADBs
;        A0.L  an ADBDataBlock, 10 bytes, for the result
; Out:   D0.L  the current address of the device, or -1 if the index is not 1 to 16
;        A0.L  the block has the type, first address, driver and data area
; Uses:  D0, A0, A1
; Apple: OS/ADBMgr/ADBMgr.a:223-241
; Doc:   Inside Macintosh: Devices (1994), page 5-43
;---------------------------------------------------------------------------------------------------
GetIndADB:
        TST.W     D0
        BLE.S     ADBNotFound                   ; less than 1: error
        CMPI.W    #numFDBAdr,D0
        BGT.S     ADBNotFound
        MOVEA.L   ADBBase,A1
        MULU.W    #fRecSize,D0
        LEA       -fRecSize(A1,D0.L),A1         ; the index starts at 1
        MOVEQ     #0,D0
        MOVE.B    fDBAddr(A1),D0
LoadBuf:
        MOVE.B    (A1),(A0)+                    ; devType
        MOVE.B    fDBOAddr(A1),(A0)+            ; origADBAddr
        MOVE.L    fDBCRA(A1),(A0)+              ; dbServiceRtPtr
        MOVE.L    fDBOpData(A1),(A0)            ; dbDataAreaAddr
        RTS

;---------------------------------------------------------------------------------------------------
; GetADBInfo                                                                                $005CC2
;
; The trap _GetADBInfo. It gives the information about the device at an address.
;
; In:    D0.B  the current address of the device
;        A0.L  an ADBDataBlock, 10 bytes, for the result
; Out:   D0.L  0, or -1 if no device has this address. For address 0, see FindFDBInfo
; Uses:  D0, D1, A0, A1
; Apple: OS/ADBMgr/ADBMgr.a:256-259
; Doc:   Inside Macintosh: Devices (1994), pages 5-43 and 5-44
;---------------------------------------------------------------------------------------------------
GetADBInfo:
        BSR.S     FindFDBInfo
        BEQ.S     LoadBuf                       ; found: fill the block
        RTS

;---------------------------------------------------------------------------------------------------
; SetADBInfo                                                                                $005CC8
;
; The trap _SetADBInfo. It installs a driver and its data area for the device at an address.
;
; In:    D0.B  the current address of the device
;        A0.L  an ADBSetInfoBlock: the driver and the data area, 8 bytes
; Out:   D0.L  0, or -1 if no device has this address. For address 0, see FindFDBInfo
; Uses:  D0, D1, A0, A1
; Apple: OS/ADBMgr/ADBMgr.a:273-279
; Doc:   Inside Macintosh: Devices (1994), pages 5-44 and 5-45
;---------------------------------------------------------------------------------------------------
SetADBInfo:
        BSR.S     FindFDBInfo
        BNE.S     SetADBInfo.DoneSet            ; no such device
        MOVE.L    (A0)+,fDBCRA(A1)
        MOVE.L    (A0),fDBOpData(A1)
SetADBInfo.DoneSet:
        RTS

;---------------------------------------------------------------------------------------------------
; FindFDBInfo                                                                               $005CD6
;
; Finds the entry of a device in the device table.
;
; In:    D0.B  the current address of the device
; Out:   D0.L  0 if found, -1 if not. For address 0 it is 0 if the table has a free entry
;        A1.L  the entry, or the first free entry if the address is not in the table
;        CCR   from D0
; Uses:  D0, D1, A1
; Apple: OS/ADBMgr/ADBMgr.a:297-313
;---------------------------------------------------------------------------------------------------
FindFDBInfo:
        MOVEQ     #numFDBAdr,D1
        MOVEA.L   ADBBase,A1
        BRA.S     FindFDBInfo.FirstFind
FindFDBInfo.FindFDBLoop:
        ADDA.W    #fRecSize,A1
FindFDBInfo.FirstFind:
        CMP.B     fDBAddr(A1),D0
        BEQ.S     FindFDBInfo.DoneFind
        TST.B     fDBAddr(A1)                   ; address 0: the end of the entries
        DBEQ      D1,FindFDBInfo.FindFDBLoop
ADBNotFound:
        MOVEQ     #-1,D0
        RTS
FindFDBInfo.DoneFind:
        MOVEQ     #0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; DefaultDev                                                                                $005CF8
;
; Adds a keyboard and a mouse to the device table if the start-up scan did not find them. Thus they
; also operate if the user connects them after the start.
;
; In:    the device table
; Uses:  D0, D1, A0, A1
; Apple: OS/ADBMgr/ADBMgr.a:1128-1138. The later routine does not add the mouse here
; Name:  Apple, ADBMgr.a:1128
;---------------------------------------------------------------------------------------------------
DefaultDev:
        MOVEQ     #kbdAddr,D0
        BSR.S     FindFDBInfo
        TST.B     D0                            ; not necessary: FindFDBInfo sets the condition codes too
        BEQ.S     DefaultDev.ChkMouse           ; there is a keyboard
        MOVE.B    #1,(A1)                       ; A1 = the first free entry. Type 1: the standard keyboard
        MOVE.B    #kbdAddr,fDBOAddr(A1)
        MOVE.B    #kbdAddr,fDBAddr(A1)
        LEA       KbdDrvr(PC),A0
        MOVE.L    A0,fDBCRA(A1)
DefaultDev.ChkMouse:
        MOVEQ     #mouseAddr,D0
        BSR.S     FindFDBInfo
        BEQ.S     DefaultDev.DefExit            ; there is a mouse
        MOVE.B    #1,(A1)
        MOVE.B    #mouseAddr,fDBOAddr(A1)
        MOVE.B    #mouseAddr,fDBAddr(A1)
        LEA       MouseDrvr(PC),A0
        MOVE.L    A0,fDBCRA(A1)
DefaultDev.DefExit:
        RTS

;---------------------------------------------------------------------------------------------------
; KbdInstall                                                                                $005D38
;
; Allocates the keyboard data for each keyboard in the device table. KbdDrvr uses this data. It has
; the keys that are down, the pointers to the KMAP and the KCHR, the dead key state, and 2 buffers
; for commands. Each keyboard starts with KMAP 0 and KCHR 0 of the ROM. _ADBReInit calls this
; routine too. Thus the keyboard does not keep the layout that the user selected. It has the layout
; of the United States (Technical Note 206).
;
; In:    the device table
; Out:   KbdType and KbdLast  the type and address of the last keyboard in the table
; Uses:  D0, D1, A0-A2
; Apple: OS/ADBMgr/ADBMgr.a:1582-1625
; Name:  Apple, ADBMgr.a:1582
;---------------------------------------------------------------------------------------------------
KbdInstall:
        MOVEQ     #numFDBAdr,D1                 ; DBF gives 17 cycles. Entry 17 is the empty command queue
        MOVEA.L   ADBBase,A1
        BRA.S     KbdInstall.FirstInstall
KbdInstall.InstallLoop:
        ADDA.W    #fRecSize,A1
KbdInstall.FirstInstall:
        MOVEQ     #kbdAddr,D0
        CMP.B     fDBOAddr(A1),D0               ; the first address: thus also a keyboard that moved
        BNE.S     KbdInstall.notKbd             ; not a keyboard
        MOVEQ     #KbdDSize,D0
        _NewPtrSysClear
        MOVEA.L   A0,A2
        MOVE.B    #2,KNumBufs(A2)               ; 2 command buffers
        SUBQ.L    #4,SP
        MOVE.L    #'KCHR',-(SP)
        CLR.W     -(SP)                         ; ID 0
        MOVE.W    #-1,RomMapInsert              ; -1 (mapTrue): the ROM map comes directly before the System map
        _GetResource
        MOVE.L    (SP)+,D0
        BEQ.S     KbdInstall.notKbd             ; not found: this keyboard gets no data
        MOVEA.L   D0,A0
        MOVE.L    (A0),KCHRPtr(A2)              ; a pointer, because the ROM does not move
        SUBQ.L    #4,SP
        MOVE.L    #'KMAP',-(SP)
        CLR.W     -(SP)                         ; ID 0
        MOVE.W    #-1,RomMapInsert
        _GetResource
        MOVE.L    (SP)+,D0
        BEQ.S     KbdInstall.notKbd             ; not found: this keyboard gets no data
        MOVEA.L   D0,A0
        MOVE.L    (A0),(A2)                     ; the KMAP pointer is at offset 0
        MOVE.L    A2,fDBOpData(A1)              ; the driver gets this block in A2
        MOVE.B    (A1),KbdType
        MOVE.B    fDBAddr(A1),KbdLast
KbdInstall.notKbd:
        DBF       D1,KbdInstall.InstallLoop
        RTS

;---------------------------------------------------------------------------------------------------
; KEYTRANS                                                                                  $005DA2
;
; The trap _KeyTrans. It converts a virtual key code and the modifier keys to characters, with the
; tables of a KCHR. First it changes the key for some keyboards: the itlk resource (smgrCurITLK) has
; a list of keys that are in different positions on a type of keyboard. The code at KeyTrans is the
; older routine. The routine also processes dead keys. A dead key, for example an accent, gives no
; character. The next key gives the character with the accent. A KCHR has a version word, 256 table
; numbers, a word with the number of tables, and the tables of 128 characters. The list of dead keys
; is after the last table. Each dead key has its table number and key code, a count, and pairs of
; characters (before and after). After them is one word for a key without a pair.
;
; An example with KCHR 0: Option and E give 0, and the state is then not 0. If the next key is A,
; the result is $87, the a with an acute accent. If the next key is X, the result is $00AB0078: the
; accent and then the x. If the next key is a dead key, the result is $AB, the first accent.
; IM: Text, page C-20, gives a different result for this condition: 0.
;
; In:    4(SP).L    the dead key state, a long in memory. It is 0, or the offset of the list of
;                   pairs from the first table
;        8(SP).W    high byte: modifiers. Low byte: key code, with bit 7 = 1 for key up
;        $A(SP).L   the KCHR
; Out:   $E(SP).L   2 words with a character or 0. If the 2 are not 0, the high word is the first
;                   character
; Uses:  D0-D2, A0, A1. The routine removes its parameters
; Apple: OS/ADBMgr/ADBMgr.a:1720-1890. The later routine uses the itlk only for the KCHR of the
;        system
; Doc:   Inside Macintosh: Text, appendix C, Keyboard-Layout Resource
;---------------------------------------------------------------------------------------------------
KEYTRANS:
        MOVEA.L   IntlSpec,A0
        CMPA.W    #-1,A0
        BEQ.S     KeyTrans                      ; no Script Manager
        MOVE.L    smgrCurITLK(A0),D0
        BEQ.S     KeyTrans                      ; the script has no itlk
        LINK.W    A6,#0
        MOVEM.L   D3-D5,-(SP)
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0
        MOVEQ     #0,D4
        MOVE.B    KbdType,D4
        SWAP      D4                            ; D4 = the keyboard type, the modifiers and the key code
        MOVE.W    ktCodeMods(A6),D4
        MOVE.W    (A0)+,D5                      ; how many entries
        BRA.S     KEYTRANS.stepLoop
        ; An entry has 4 words: the keyboard type, the modifiers with the key code, a mask of the
        ; bits that count, and the new modifiers with the key code.
KEYTRANS.beginLoop:
        MOVE.L    (A0)+,D0
        MOVE.W    (A0)+,D1
        MOVE.W    (A0)+,D2
        MOVE.L    D4,D3
        AND.W     D1,D3                         ; only the bits that count
        CMP.L     D0,D3
        BNE.S     KEYTRANS.stepLoop             ; a different key or keyboard
        AND.W     D1,D2                         ; the new bits, and the other bits of the key
        NOT.W     D1
        AND.W     D1,D4
        OR.W      D4,D2
        MOVE.W    D2,ktCodeMods(A6)
        BRA.S     KEYTRANS.endLoop
KEYTRANS.stepLoop:
        DBF       D5,KEYTRANS.beginLoop
KEYTRANS.endLoop:
        MOVEM.L   (SP)+,D3-D5
        UNLK      A6
KeyTrans:
        MOVE.L    (SP)+,D0                      ; the return address
        MOVEA.L   (SP)+,A0                      ; A0 = the dead key state
        MOVE.W    (SP)+,D1                      ; D1 = modifiers and key code
        MOVEA.L   (SP)+,A1                      ; A1 = the KCHR
        MOVE.L    D0,-(SP)
        MOVEM.L   D3/A2,-(SP)
        MOVE.W    D1,D2
        LSR.W     #8,D2                         ; D2 = the modifiers
        MOVE.B    ktIndex(A1,D2.W),D2           ; D2 = the table number for these modifiers
        MOVEQ     #$7F,D0
        AND.B     D1,D0                         ; D0 = the key code
        ; Make D1: bit 31 = key up, bits 8-15 = table number, bits 0-7 = key code. The low word is
        ;          then the same as in a dead key entry.
        EXT.W     D1                            ; move the up/down bit to bit 31
        EXT.L     D1
        MOVE.B    D2,D1
        LSL.W     #8,D1
        MOVE.B    D0,D1
        LSL.W     #7,D2                         ; D2 = the offset of the character: table * 128 + key code
        OR.B      D1,D2
        ADDA.W    #ktTables,A1
        MOVE.B    0(A1,D2.W),D0                 ; D0 = the character
        BEQ.S     KEYTRANS.mightBeDead          ; 0: a dead key, or a key without a character
        TST.L     D1
        BMI.S     KEYTRANS.exitTrans            ; key up: a dead key state does not change
        MOVE.L    (A0),D3
        BEQ.S     KEYTRANS.exitTrans            ; no dead key before: the character is complete
        ; The key before was a dead key. Look for a pair that starts with this character.
        CLR.L     (A0)                          ; use the dead key only one time
        LEA       0(A1,D3.L),A2                 ; A2 = its list of pairs
        MOVE.W    (A2)+,D2
        BEQ.S     KEYTRANS.noComp               ; no pairs
        SUBQ.W    #1,D2
KEYTRANS.compLoop:
        CMP.B     (A2)+,D0
        BEQ.S     KEYTRANS.gotComp
        ADDQ.L    #1,A2
        DBF       D2,KEYTRANS.compLoop
KEYTRANS.noComp:
        SWAP      D0                            ; the high word is the accent, and the character follows it
        MOVE.W    (A2),D0
        SWAP      D0
        BRA.S     KEYTRANS.exitTrans
KEYTRANS.gotComp:
        MOVE.B    (A2),D0                       ; the character with the accent
        BRA.S     KEYTRANS.exitTrans
        ; The table has 0 for this key. Look in the list of dead keys, which is after the last
        ; table.
KEYTRANS.mightBeDead:
        MOVE.W    ktCount-ktTables(A1),D3       ; the number of tables
        LSL.W     #7,D3                         ; 128 bytes for each table
        LEA       0(A1,D3.W),A2
        MOVE.W    (A2)+,D2
        BEQ.S     KEYTRANS.exitTrans            ; no dead keys: the result is 0
        SUBQ.W    #1,D2
KEYTRANS.deadLoop:
        CMP.W     (A2)+,D1                      ; the same table and key?
        BEQ.S     KEYTRANS.gotDead              ; yes
        MOVE.W    (A2)+,D3
        LSL.W     #1,D3
        LEA       2(A2,D3.W),A2                 ; go to the subsequent entry: after the pairs and the last word
        DBF       D2,KEYTRANS.deadLoop
KEYTRANS.exitTrans:
        MOVEM.L   (SP)+,D3/A2
        MOVE.L    D0,4(SP)                      ; the result
        RTS
KEYTRANS.gotDead:
        TST.L     D1
        BMI.S     KEYTRANS.upDead               ; key up
        MOVE.L    (A0),D3
        BEQ.S     KEYTRANS.saveState            ; no dead key before this one
        ; There are 2 dead keys, one after the other. The first gives its accent as a character.
        MOVEQ     #0,D2
        MOVE.W    0(A1,D3.L),D2                 ; the number of its pairs
        LSL.W     #1,D2                         ; 2 bytes for each pair
        ADD.L     D2,D3
        MOVE.W    2(A1,D3.L),D0                 ; the word after the pairs: the accent
KEYTRANS.saveState:
        TST.W     (A2)
        BEQ.S     KEYTRANS.noPairs              ; no pairs
        MOVE.L    A2,D2
        SUB.L     A1,D2
        MOVE.L    D2,(A0)                       ; keep the offset of the pairs for the next key
        BRA.S     KEYTRANS.exitTrans
KEYTRANS.noPairs:
        CLR.L     (A0)                          ; no pairs: this key gives its word immediately
        SWAP      D0                            ; the accent before it goes first
        MOVE.W    2(A2),D0
        BRA.S     KEYTRANS.exitTrans
KEYTRANS.upDead:
        MOVE.W    (A2)+,D3                      ; a key-up event for a dead key has its accent
        LSL.W     #1,D3
        MOVE.W    0(A2,D3.W),D0
        BRA.S     KEYTRANS.exitTrans

;---------------------------------------------------------------------------------------------------
; RSetKMap                                                                                  $005EB0
;
; Clears the key maps, so that no key is down. It also clears KeyLast and HiKeyLast, and thus stops
; the autoKey events.
;
; In:    none
; Uses:  D0, A0
; Apple: OS/ADBMgr/ADBMgr.a:1112-1117
; Name:  Apple, ADBMgr.a:1112
;---------------------------------------------------------------------------------------------------
RSetKMap:
        LEA       KeyMap,A0
        MOVEQ     #8,D0                         ; 9 words: KeyMap, KeypadMap and KeyLast
RSetKMap.clear:
        CLR.W     (A0)+
        DBF       D0,RSetKMap.clear
        CLR.W     HiKeyLast                     ; the other word of the last key message
        RTS
