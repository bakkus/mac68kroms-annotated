; IOCORE.s
; Device Manager (OS/DeviceMgr.a)
; $002DB4-$003306
;
; The Device Manager gives the requests of programs to the drivers, for example .Sony for the floppy
; disks. The traps _Open, _Close, _Read and _Write come here for files too. A positive reference
; number is a file, and the routine jumps to the File Manager. OPEN does the same if the name does
; not start with a period, or if there is no driver with this name. It does not do this for a desk
; accessory.
;
; UNIT TABLE. UTableBase points to a table of handles, one for each driver. InitIOMgr in
; InitIOMgr.s makes it with 64 entries (UnitNtryCnt). An entry of 0 is empty. The reference
; number of a driver is negative: -1 is entry 0, and -2 is entry 1. MapUnit and MpUnitNum find the
; entry.
;
; DCE. Each handle is for a device control entry, a block of 50 bytes in the system heap.
;
;     0      dCtlDriver: the handle of the driver, or a pointer if the driver is in ROM
;     4      dCtlFlags, high byte: the calls that the driver accepts, and dNeedLock
;     5      low byte: the state, with dOpened, dRAMBased and drvrActive
;     6      dCtlQueue, the queue of requests: dCtlQHead is at 8, dCtlQTail at $C
;     $10    dCtlPosition, the position for a read or write
;     $14    dCtlStorage, for the driver
;     $18    dCtlRefNum
;     $1A    the time of the last call, the window, the delay, the events and the menu.
;            The Desk Manager in DESKMGR.s uses these fields
;
; A driver starts with a header. Its first 8 bytes go into the DCE. Then come the offsets of its 5
; routines (open, prime, control, status, close) and its name. Prime does the reads and the writes.
;
; HOW A REQUEST WORKS. The parameter block of the caller is also the element of the queue.
;
;     1. Read, WRITE, Control and Status go to IORWCS. It finds the DCE and examines its flags.
;        It sets ioResult to 1, for a request that is not complete.
;     2. DoAsyncIO puts the block at the end of the queue. If the driver is active, this is all.
;     3. DoImedIO selects the routine of the driver. GoDriver loads the driver if it is purged,
;        locks it, and calls the routine with A0 = the block and A1 = the DCE.
;     4. The driver starts the work and returns. Then its interrupt handler can do the work. It can
;        use Fetch and Stash to move one byte.
;     5. At the end, the driver jumps to IODone with A1 = the DCE and D0 = the result. IODone
;        unlocks the driver, but not if dNeedLock is 1. It removes the block from the queue, writes
;        ioResult and calls the completion routine. Then it starts the next request with step 3.
;
; An asynchronous call does not wait for the end. A synchronous call waits in IORWCS until ioResult
; is not positive. An immediate call goes directly to step 3, without the queue. The driver must
; then return with an RTS and not through IODone, because IODone completes the first block of the
; queue.
;
; Drivers find Fetch, Stash and IODone through the vectors JFetch, JStash and JIODone.
;
; WHERE TO START. Read IORWCS, DoAsyncIO, GoDriver and IODone first. Then read OPEN, which finds a
; driver in the unit table or loads it from a resource 'DRVR'.
;
; FAULTS. DoAsyncIO, Read and DrvrInstall have faults.

IOCORE:
FSIODneTbl:
        ; The start-up code makes JFetch, JStash and JIODone in low memory from these 3 offsets.
        ; Each points to a routine of the Device Manager.
        DC.W      Fetch-FSIODneTbl              ; JFetch
        DC.W      Stash-FSIODneTbl              ; JStash
        DC.W      IODone-FSIODneTbl             ; JIODone

;---------------------------------------------------------------------------------------------------
; Fetch                                                                                     $002DBA
;
; Gives a driver the next byte of the current request. A driver that sends bytes one at a time calls
; this through JFetch, usually from an interrupt handler. Fetch and Stash use the same code, and bit
; 15 of D0 tells them apart.
;
; In:    A1    the device control entry (DCE) of the driver
; Out:   D0.B  the byte
;        D0.W  bit 15 = this is the last byte. D0.L is then negative, and N is set
; Uses:  D0
; Apple: OS/DeviceMgr.a:294-324
; Map:   FETCH
;---------------------------------------------------------------------------------------------------
Fetch:
        BCLR      #$F,D0                        ; 0 = Fetch
FetchStash:
        MOVEM.L   D1/A2-A3,-(SP)
        MOVE.L    dCtlQHead(A1),D1              ; the request at the head of the queue
        BEQ.S     IOCoreErr                     ; no request: the driver has an error
        MOVEA.L   D1,A3
        MOVE.L    ioNumDone(A3),D1
        MOVEA.L   ioBuffer(A3),A2
        BCLR      #$F,D0                        ; which one? The byte for Stash is in the low part
        BNE.S     Fetch.StashOne                ; Stash
        MOVE.B    0(A2,D1.L),D0
        BRA.S     Fetch.FinishFS
Fetch.StashOne:
        MOVE.B    D0,0(A2,D1.L)
Fetch.FinishFS:
        ADDQ.L    #1,D1
        MOVE.L    D1,ioNumDone(A3)
        CMP.L     ioByteCount(A3),D1
        BLT.S     Fetch.FSDone                  ; more bytes to do
        BSET      #$F,D0                        ; this was the last byte
Fetch.FSDone:
        EXT.L     D0                            ; bit 15 goes into N
        MOVEM.L   (SP)+,D1/A2-A3
        RTS
IOCoreErr:
        MOVEQ     #dsIOCoreErr,D0               ; a system error. There is no RTS: if a debugger continues, the code goes into Stash
        _SysError

;---------------------------------------------------------------------------------------------------
; Stash                                                                                     $002DFE
;
; Stores the next byte that a driver received in the buffer of the current request. A driver calls
; this through JStash.
;
; In:    A1    the device control entry (DCE) of the driver
;        D0.B  the byte
; Out:   D0.W  bit 15 = the request is complete. D0.L is then negative, and N is set
; Uses:  D0
; Apple: OS/DeviceMgr.a:339-340
; Map:   STASH
;---------------------------------------------------------------------------------------------------
Stash:
        BSET      #$F,D0                        ; 1 = Stash
        BRA.S     FetchStash
IOOK:
        ; DoImedIO comes here for a request of 0 bytes. The code continues into IODone.
        MOVEQ     #noErr,D0

;---------------------------------------------------------------------------------------------------
; IODone                                                                                    $002E06
;
; A driver jumps here, through JIODone, when its request is complete. The routine removes the
; request from the queue, stores the result, calls the completion routine, and starts the next
; request.
;
; In:    A1    the device control entry (DCE) of the driver
;        D0.W  the result
; Out:   D0.W  the same result
; Uses:  D0, D1, A0, and what the driver and the completion routine change, but not A1
; Apple: OS/DeviceMgr.a:359-378
; Map:   IODONE
;---------------------------------------------------------------------------------------------------
IODone:
        MOVE.W    D0,-(SP)
        BSR.S     FinishRequest
        MOVE.W    (SP)+,D0
        RTS

;---------------------------------------------------------------------------------------------------
; FinishRequest                                                                             $002E0E
;
; Does the work of IODone. It marks the driver as not active, removes the first request from the
; queue, and starts the driver again if there is one more request.
;
; In:    A1    the DCE
;        D0.W  the result
; Out:   none
; Uses:  D0, D1, A0, and what the driver and the completion routine change, but not A1
; Name:  ours, @1 in IODone, DeviceMgr.a:380
; Apple: OS/DeviceMgr.a:380-395
;---------------------------------------------------------------------------------------------------
FinishRequest:
        MOVE.L    dCtlQHead(A1),D1
        BEQ.S     DeActImed                     ; no request in the queue, for example after a call that ignored the queue
        MOVE.W    SR,-(SP)
        MOVE.W    SR,D1                         ; for PostCompletion: the completion routine has the old interrupt level
        ORI.W     #hiIntMask,SR                 ; interrupt handlers can also add to the queue
        BSR.S     DeActDrvr
        BSR.S     PostCompletion
        ORI.W     #hiIntMask,SR                 ; PostCompletion changed the level
        TST.L     dCtlQHead(A1)                 ; is there one more request?
        BNE.S     GoIO                          ; yes: start the driver again. GoIO restores the status register
        MOVE.W    (SP)+,SR
        RTS

;---------------------------------------------------------------------------------------------------
; DeActDrvr                                                                                 $002E2E
;
; Marks a driver as not active, and unlocks the driver and its DCE. Memory can thus move them while
; the driver has no work. A driver with the flag dNeedLock stays locked.
;
; In:    A1  the DCE
; Out:   none
; Uses:  A0
; Name:  Apple, DeviceMgr.a:402
; Apple: OS/DeviceMgr.a:397-417. The source there uses _HUnlock
;---------------------------------------------------------------------------------------------------
DeActDrvr:
        BCLR      #drvrActive,dCtlFlags+1(A1)
DeActImed:
        BTST      #dNeedLock,dCtlFlags(A1)
        BNE.S     DeActDrvr.IORTS7              ; it must stay locked
        MOVEA.L   (A1),A0                       ; dCtlDriver: the handle, or the address of a driver in ROM
        BCLR      #lock,(A0)                    ; the lock bit is in the high byte of the master pointer
        ; Find the handle of the DCE from its address. The long before a block on the heap is the
        ; offset of its master pointer from the start of the zone. All DCEs are in the system heap.
        MOVEA.L   SysZone,A0
        ADDA.L    handle-blkData(A1),A0
        BCLR      #lock,(A0)
DeActDrvr.IORTS7:
        RTS

;---------------------------------------------------------------------------------------------------
; PostCompletion                                                                            $002E50
;
; Removes the first request from the queue of a driver, stores its result, and calls its completion
; routine.
;
; In:    A1    the DCE. Its queue must not be empty
;        D0.W  the result
;        D1.W  the status register for the completion routine
; Out:   SR    the value from D1
; Uses:  D0, D1, A0, and what the completion routine changes, but not A1
; Name:  Apple, DeviceMgr.a:436
; Apple: OS/DeviceMgr.a:419-463
;---------------------------------------------------------------------------------------------------
PostCompletion:
        MOVEA.L   dCtlQHead(A1),A0
        CMPI.W    #ioQType,qType(A0)            ; is this an I/O request?
        BNE.S     IOCoreErr                     ; no: the queue is bad
        MOVE.L    (A0),dCtlQHead(A1)            ; the next request becomes the first
        BNE.S     PostCompletion.removed
        CLR.L     dCtlQTail(A1)                 ; the queue is empty
PostCompletion.removed:
        MOVE.W    D1,SR
        MOVE.W    D0,ioResult(A0)               ; a caller that waits in IORWCS continues now
        BLE.S     PostCompletion.stored
        CLR.W     ioResult(A0)                  ; a positive result is not an error
PostCompletion.stored:
        MOVE.L    ioCompletion(A0),D1
        BEQ.S     PostCompletion.done           ; no completion routine
        MOVE.L    A1,-(SP)
        MOVEA.L   D1,A1
        EXT.L     D0                            ; D0.L = the result, with its condition codes
        JSR       (A1)                          ; A0 = the parameter block
        MOVEA.L   (SP)+,A1
PostCompletion.done:
        RTS

;---------------------------------------------------------------------------------------------------
; DoAsyncIO                                                                                 $002E84
;
; Puts a request in the queue of a driver. If the driver does nothing at this time, the routine
; starts it. Asynchronous and synchronous calls both use this.
;
; In:    A0    the parameter block
;        A1    the DCE
; Out:   D0.W  noErr if the request waits in the queue, or the result of the driver
; Uses:  D0, D1, A0, and what the driver and the completion routine change, but not A1
; Name:  Apple, DeviceMgr.a:480
; Apple: OS/DeviceMgr.a:465-526
;---------------------------------------------------------------------------------------------------
DoAsyncIO:
        MOVE.L    A1,D1                         ; a copy of the DCE
        LEA       dCtlQueue(A1),A1
        MOVE.W    SR,-(SP)
        ORI.W     #hiIntMask,SR                 ; interrupt handlers can also change the queue
        JSR       Enqueue(PC)
        MOVEA.L   D1,A1
GoIO:
        BSET      #drvrActive,dCtlFlags+1(A1)   ; mark the driver as active. Was it active before?
        BEQ.S     DoAsyncIO.start               ; no: start it
        MOVEQ     #noErr,D0                     ; yes: IODone starts this request later
        MOVE.W    (SP)+,SR
        RTS
DoAsyncIO.start:
        MOVE.W    (SP)+,SR
        MOVEA.L   dCtlQHead(A1),A0
DoImedIO:
        ; An immediate call comes directly here, without the queue. Find the driver routine for the
        ; trap.
        MOVEQ     #drvrCtl,D1
        CMPI.B    #aCtlCmd,ioTrap+1(A0)         ; _Control?
        BEQ.S     GoDriver
        MOVEQ     #drvrStatus,D1
        CMPI.B    #aStsCmd,ioTrap+1(A0)         ; _Status?
        BEQ.S     GoDriver
        ; It is _Read or _Write. A request of 0 bytes does not go to the driver. It is complete
        ; immediately. For an immediate call this is an error in the code. IODone takes the first
        ; request in the queue, which is not this one. A request that the driver does at this time
        ; then ends with no error. With or without a request in the queue, ioResult of this call
        ; stays 1, "in progress".
        TST.L     ioByteCount(A0)
        BEQ.W     IOOK
        ; Calculate the position. Bits 0 and 1 of ioPosMode: 0 = the position now, 1 = from the
        ; start, 3 = from the position now. The rotation puts bit 0 in N and bit 1 in C.
        MOVE.W    ioPosMode(A0),D0
        MOVE.L    ioPosOffset(A0),D1
        ROXR.B    #2,D0
        BPL.S     DoAsyncIO.prime               ; 0 or 2: the position does not change
        BCC.S     DoAsyncIO.setPos              ; 1: from the start
        ADD.L     dCtlPosition(A1),D1           ; 3: add the position
DoAsyncIO.setPos:
        MOVE.L    D1,dCtlPosition(A1)
        ; The code continues into GoDriver.
DoAsyncIO.prime:
        MOVEQ     #drvrPrime,D1

;---------------------------------------------------------------------------------------------------
; GoDriver                                                                                  $002EDE
;
; Calls one routine of a driver. If the driver is in RAM, it can be unlocked or purged between
; calls. The routine loads it again if necessary, and locks the driver and its DCE. DeActDrvr
; unlocks them when a request of the queue is complete. After an immediate call that ends with an
; RTS, they stay locked.
;
; In:    A0    the parameter block
;        A1    the DCE
;        D1.W  the offset in the driver header that holds the offset of the routine: drvrOpen,
;        drvrPrime, drvrCtl, drvrStatus or drvrClose
; Out:   D0.L  the result of the driver, or unitEmptyErr, or the error of _LoadResource. The
;        condition codes are those of D0
;        to the driver: A0 and A1 as above, D0 = 0
; Uses:  D0, D1, and what the driver and ResErrProc change, but not D3-D7 and A1-A6
; Name:  Apple, DeviceMgr.a:543
; Apple: OS/DeviceMgr.a:528-601
;---------------------------------------------------------------------------------------------------
GoDriver:
        MOVE.L    (A1),D0                       ; dCtlDriver
        BNE.S     GoDriver.driver
        MOVEQ     #-$16,D0                      ; unitEmptyErr: there is no driver
        MOVE.W    D0,ioResult(A0)
        RTS
GoDriver.driver:
        MOVEM.L   D3-D7/A1-A6,-(SP)
        MOVEA.L   D0,A2
        BTST      #dRAMBased,dCtlFlags+1(A1)    ; dCtlDriver is a handle or a pointer?
        BEQ.S     GoDriver.call                 ; a pointer: the driver is in ROM
        ; Lock the DCE. DeActDrvr explains how to find its master pointer.
        MOVEA.L   SysZone,A3
        ADDA.L    handle-blkData(A1),A3
        BSET      #lock,(A3)
        TST.L     (A2)                          ; is the driver purged?
        BNE.S     GoDriver.inRAM                ; no
        MOVE.L    A2,-(SP)
        _LoadResource
        MOVE.W    ResErr,D0
        BNE.S     GoDriver.GoError              ; the driver is lost
GoDriver.inRAM:
        EXG       A0,A2                         ; _HLock must have the handle in A0
        _HLock
        EXG       A0,A2
        ; Make a pointer from the handle. The high byte of a master pointer has flags, and the stack
        ; is a simple place to clear that byte.
        MOVE.L    (A2),-(SP)
        CLR.B     (SP)
        MOVEA.L   (SP)+,A2
GoDriver.call:
        MOVE.W    0(A2,D1.W),D1                 ; the offset of the routine
        MOVEQ     #0,D0
        JSR       0(A2,D1.W)
        BRA.S     GoDriver.RegExit
GoDriver.GoError:
        MOVE.W    D0,ioResult(A0)
GoDriver.RegExit:
        EXT.L     D0                            ; condition codes for the caller
        MOVEM.L   (SP)+,D3-D7/A1-A6
        RTS

;---------------------------------------------------------------------------------------------------
; MapUnit                                                                                   $002F36
;
; Finds the device control entry for a driver reference number. The number is -1 for unit 0, -2 for
; unit 1, and so on. If the number is bad, the routine does not return to its caller. It removes the
; saved registers of the caller from the stack, and returns the error directly to the trap
; dispatcher.
;
; In:    D2.W  the reference number
;        D5    the parameter block, only for the error
;        stack the caller pushed D3-D5 and A2-A4 immediately before the call
; Out:   A1    the DCE
;        A2    the handle of the DCE
;        On an error: D0.L = badUnitErr, also in ioResult, and A0 = the parameter block
; Uses:  D0, D2-D5, A0-A4. Without an error, only D2, A1 and A2 change
; Name:  Apple, DeviceMgr.a:617
; Apple: OS/DeviceMgr.a:604-638
;---------------------------------------------------------------------------------------------------
MapUnit:
        NOT.W     D2                            ; -1 becomes 0
        BMI.S     MapUnit.badUnit               ; a positive number is a file, not a driver
        CMP.W     UnitNtryCnt,D2
        BGE.S     MapUnit.badUnit               ; above the end of the unit table
        ASL.W     #2,D2                         ; 4 bytes for each unit
        MOVEA.L   UTableBase,A1
        MOVE.L    0(A1,D2.W),D2
        BEQ.S     MapUnit.badUnit               ; nothing is installed in this unit
        MOVEA.L   D2,A2
        MOVE.L    (A2),D2
        BEQ.W     IOCoreErr                     ; a DCE must not be purged: system error
        MOVEA.L   D2,A1
        RTS
MapUnit.badUnit:
        MOVEA.L   D5,A0
        MOVEM.L   (SP)+,D0/D3-D5/A2-A4          ; D0 only takes the return address from the stack
        MOVEQ     #-$15,D0                      ; badUnitErr
        MOVE.W    D0,ioResult(A0)
        RTS
ToFSOpen:
        ; This is a part of OPEN. The name has no period or no driver has it, thus the File Manager
        ; opens a file.
        MOVEA.L   D5,A0
        MOVE.W    ioTrap(A0),D1                 ; the File Manager must have the trap word again
        MOVEM.L   (SP)+,D3-D5/A2-A4
        CMPI.B    #$40,ioPermssn(A0)            ; $40 = a desk accessory
        BEQ.S     MapUnit.notFound              ; yes: it cannot be a file
        JMP       FILEOPEN(PC)
MapUnit.notFound:
        MOVEQ     #-$17,D0                      ; openErr
        BRA.W     OpenExit

;---------------------------------------------------------------------------------------------------
; OPEN                                                                                      $002F82
;
; The trap _Open. If the name starts with a period, this is a driver, and the Device Manager opens
; it. If not, or if no driver has the name, the File Manager opens a file. The routine finds the
; driver in the unit table or loads it from a resource 'DRVR', and then calls its open routine. Desk
; accessories are also drivers, but their names have no period. The Desk Manager puts $40 in
; ioPermssn to show that it opens one.
;
; In:    A0    the parameter block: ioNamePtr, ioPermssn
;        D1.W  the trap word
; Out:   D0.W  the result, also in ioResult. The high word is 0 if the result comes from ResErr
;        ioRefNum  the reference number of the driver, or 0 after an error of its open routine
; Uses:  D0-D2, A0, A1, and what ResErrProc changes
; Apple: OS/DeviceMgr.a:717-1193. The source there also opens drivers for NuBus slots, which the SE
;        does not have
; Map:   OPEN
;---------------------------------------------------------------------------------------------------
OPEN:
        MOVEM.L   D3-D5/A2-A4,-(SP)
        MOVE.L    A0,D5                         ; D5 = the parameter block
        MOVE.W    D1,ioTrap(A0)
        MOVE.W    ioPermssn-1(A0),D2            ; D2.B = ioPermssn
        MOVEA.L   ioNamePtr(A0),A0
        MOVEQ     #0,D1
        MOVE.B    (A0)+,D1                      ; D1 = the length, A0 = the first character
        CMPI.B    #$40,D2                       ; $40 = a desk accessory
        BEQ.W     OPEN.NonSlotDrvr
        CMPI.B    #'.',(A0)
        BNE.S     ToFSOpen                      ; no period: a file
        ; Step 1. Compare the name with the name of each installed driver.
OPEN.NonSlotDrvr:
        MOVEA.L   UTableBase,A3
        MOVE.W    UnitNtryCnt,D2
        MOVEQ     #-1,D4                        ; the reference number of unit 0
OPEN.CkInstLoop:
        MOVE.L    (A3)+,D0                      ; the next entry of the unit table
        BEQ.S     OPEN.NextEntry                ; nothing in this unit
        MOVEA.L   D0,A2                         ; A2 = the handle of the DCE
        MOVE.L    (A2),D0
        BEQ.S     OPEN.NextEntry                ; the DCE is purged
        MOVEA.L   D0,A1
        BTST      #dRAMBased,dCtlFlags+1(A1)    ; the MOVEA below does not change the condition codes
        MOVEA.L   (A1),A1                       ; dCtlDriver
        BEQ.S     OPEN.header                   ; in ROM: A1 is a pointer
        MOVE.L    A1,D0
        BEQ.S     OPEN.NextEntry                ; no driver
        MOVEA.L   (A1),A1
OPEN.header:
        MOVE.L    A1,D0
        BEQ.S     OPEN.NextEntry                ; the driver is purged
        LEA       drvrName(A1),A1
        MOVE.L    D1,D0
        SWAP      D0                            ; _CmpString must have the 2 lengths in D0, this one in the high word
        MOVE.B    (A1)+,D0
        CMP.B     D0,D1
        BNE.S     OPEN.NextEntry                ; the lengths are different
        _CmpString
        BEQ.W     OPEN.DrvrLock                 ; the same name: D4 = the reference number, A2 = the handle of the DCE
OPEN.NextEntry:
        SUBQ.W    #1,D4
        SUBQ.W    #1,D2
        BGT.S     OPEN.CkInstLoop
        ; Step 2. Get the driver from a resource file or from the ROM.
        SUBQ.W    #4,SP                         ; space for the result
        MOVE.L    #'DRVR',-(SP)
        MOVEA.L   D5,A0
        MOVE.L    ioNamePtr(A0),-(SP)
        MOVE.W    #$FFFF,RomMapInsert           ; MapTrue: look also in the resources in ROM, for the next call only
        _GetNamedResource
        MOVE.L    (SP)+,D3                      ; D3 = the handle of the driver
        BNE.S     OPEN.gotDrvr
        MOVE.W    ResErr,D0
        BEQ.W     ToFSOpen                      ; no such driver: let the File Manager try
        CMPI.W    #-$C0,D0                      ; resNotFound
        BEQ.W     ToFSOpen
        BRA.W     OpenEnd                       ; a different error, for example no memory
        ; Step 3. The resource ID is the unit number. Make a DCE for this unit, if it has none.
OPEN.gotDrvr:
        CLR.W     -(SP)                         ; space for the ID
        MOVE.L    SP,D0
        MOVE.L    D3,-(SP)                      ; the resource
        MOVE.L    D0,-(SP)                      ; where to put the ID
        CLR.L     -(SP)                         ; do not give the type
        CLR.L     -(SP)                         ; do not give the name
        MOVE.W    #$FFFF,RomMapInsert
        _GetResInfo
        MOVE.W    (SP)+,D4
        NOT.W     D4                            ; D4 = the reference number
        MOVE.W    D4,D0
        BSR.W     MpUnitNum
        BMI.W     OpenEnd                       ; a bad number
        BNE.S     OPEN.DInstalled               ; the unit has a DCE: use it
        MOVE.W    D4,D0
        MOVEA.L   D3,A0                         ; A0 = the driver header
        MOVEA.L   (A0),A0
        BTST      #dNeedLock,(A0)               ; in drvrFlags. The other bits have a similar meaning
        BEQ.S     OPEN.noLock
        DC.W      $A43D                         ; _DrvrInstall ,LOCK: put the DCE low in the heap, where it can stay locked
        BRA.S     OPEN.installed
OPEN.noLock:
        _DrvrInstall
OPEN.installed:
        BNE.W     OpenEnd
        ; Step 4. Put the driver in the DCE.
OPEN.DInstalled:
        MOVE.W    D4,D2
        BSR.W     MapUnit
        BSET      #dOpened,dCtlFlags+1(A1)      ; is there an open driver in this unit?
        BNE.W     OPEN.DrvrLock                 ; yes: use that one, without a comparison of the names
        MOVEQ     #1<<dRAMBased,D0              ; assume that the driver is in RAM
        MOVE.L    D3,(A1)                       ; dCtlDriver = the handle
        MOVEA.L   D3,A0
        MOVE.L    (A0),D3
        AND.L     Lo3Bytes,D3                   ; remove the flags from the master pointer
        MOVE.L    ROMBase,-(SP)
        CLR.B     (SP)                          ; the same for the address of the ROM
        CMP.L     (SP)+,D3                      ; the ROM is above the RAM
        BCS.S     OPEN.copyHeader               ; in RAM
        MOVE.L    D3,(A1)                       ; in ROM: dCtlDriver = the pointer
        MOVEQ     #0,D0
OPEN.copyHeader:
        MOVEA.L   D3,A0
        MOVE.W    (A0)+,dCtlFlags(A1)           ; drvrFlags
        MOVE.B    D0,dCtlFlags+1(A1)            ; this also clears dOpened again
        MOVE.L    (A0)+,dCtlDelay(A1)           ; drvrDelay and drvrEMask
        MOVE.W    (A0)+,dCtlMenu(A1)            ; drvrMenu
        ; Step 5. Lock the driver and the DCE, if the driver asks for it.
OPEN.DrvrLock:
        MOVEA.L   (A2),A1
        BTST      #dNeedLock,dCtlFlags(A1)
        BEQ.S     OPEN.FoundUnit
        MOVEA.L   (A1),A0
        BTST      #dRAMBased,dCtlFlags+1(A1)
        BEQ.S     OPEN.lockDCE
        _HLock
OPEN.lockDCE:
        MOVEA.L   A2,A0
        _HLock
        ; Step 6. Examine the permission. It is an error to ask for a read or write that the driver
        ; does not have. The OR and the EOR find the bits that are in ioPermssn and not in
        ; dCtlFlags.
OPEN.FoundUnit:
        MOVEA.L   D5,A0
        MOVE.W    D4,ioRefNum(A0)
        MOVEQ     #-$17,D0                      ; openErr
        MOVE.B    dCtlFlags(A1),D1
        MOVE.W    D1,D2
        OR.B      ioPermssn(A0),D1
        EOR.B     D2,D1
        ANDI.B    #1<<dReadEnable+1<<dWritEnable,D1
        BNE.W     OpenEnd
        ; Step 7. Call the open routine of the driver. If the driver is open, do this only for a
        ; desk accessory.
        BSET      #dOpened,dCtlFlags+1(A1)
        BEQ.S     OPEN.callOpen                 ; not open before
        CMPI.B    #$40,ioPermssn(A0)
        BNE.S     OpenOK                        ; open before: no error
OPEN.callOpen:
        MOVEQ     #drvrOpen,D1
        BSR.W     GoDriver
        BPL.S     OPEN.opened                   ; no error
        MOVEA.L   D5,A0
        CLR.W     ioRefNum(A0)
        BCLR      #dOpened,dCtlFlags+1(A1)      ; the driver is closed after this, also a desk accessory that was open before
        BRA.S     UnLkStuff
OPEN.opened:
        NOP                                     ; no effect. In Apple's source, the code for slots comes after this
ToUnLkStuff:
        ; Step 8. Unlock the driver and the DCE. GoDriver locks them again for each request.
        BTST      #dNeedLock,dCtlFlags(A1)
        BNE.S     OpenEnd
UnLkStuff:
        MOVEA.L   (A1),A0                       ; dCtlDriver
        BTST      #dRAMBased,dCtlFlags+1(A1)
        BEQ.S     OpenEnd
        EXG       D0,D3                         ; D3 keeps the result while the trap uses D0
        _HUnlock
        EXG       D0,D3
        BTST      #dNeedLock,dCtlFlags(A1)      ; the flag can be set here after an error in step 7, or if CLOSE comes here
        BNE.S     OpenEnd
        MOVEA.L   A2,A0                         ; the DCE
        EXG       D0,D3
        _HUnlock
        EXG       D0,D3
OpenEnd:
        ; The common end for many routines of the Device Manager.
        MOVEA.L   D5,A0
        MOVEM.L   (SP)+,D3-D5/A2-A4
OpenExit:
        MOVE.W    D0,ioResult(A0)
        RTS

;---------------------------------------------------------------------------------------------------
; OpenOK                                                                                    $003120
;
; The end of OPEN if the driver is open before, of CLOSE if it is not open, and of Status for
; csCode 1. After a call of the driver, OPEN and CLOSE end at OpenEnd with its result.
;
; In:    D5     the parameter block
;        stack  D3-D5 and A2-A4
; Out:   D0.L   noErr, also in ioResult
;        A0     the parameter block
; Uses:  D0, D3-D5, A0, A2-A4. D3-D5 and A2-A4 get the values of the
;        caller again
; Name:  Apple, DeviceMgr.a:1192
; Apple: OS/DeviceMgr.a:1192-1193
;---------------------------------------------------------------------------------------------------
OpenOK:
        MOVEQ     #noErr,D0
        BRA.S     OpenEnd

;---------------------------------------------------------------------------------------------------
; CLOSE                                                                                     $003124
;
; The trap _Close. A positive reference number is a file, for the File Manager. For a driver, the
; routine waits until the driver completes all its requests, and calls its close routine.
;
; In:    A0    the parameter block: ioRefNum
;        D1.W  the trap word
; Out:   D0.L  the result, also in ioResult
; Uses:  D0-D2, A0, A1
; Apple: OS/DeviceMgr.a:1195-1259
; Map:   CLOSE
;---------------------------------------------------------------------------------------------------
CLOSE:
        MOVE.W    ioRefNum(A0),D2
        BMI.S     CLOSE.IOClose                 ; negative: a driver
        JMP       FILECLOSE(PC)
CLOSE.IOClose:
        MOVEM.L   D3-D5/A2-A4,-(SP)
        MOVE.L    A0,D5
        BSR.W     MapUnit
        BTST      #dOpened,dCtlFlags+1(A1)
        BEQ.S     OpenOK                        ; not open: no error
        ; Only an interrupt handler can end this loop. If interrupts are off, the Macintosh stops
        ; here.
CLOSE.wait:
        BTST      #drvrActive,dCtlFlags+1(A1)
        BNE.S     CLOSE.wait
        MOVEQ     #drvrClose,D1
        BSR.W     GoDriver
        CMPI.W    #-$18,D0                      ; closErr: the driver refuses
        BEQ.S     ToUnLkStuff                   ; it stays open
        BCLR      #dOpened,dCtlFlags+1(A1)
        BRA.S     UnLkStuff

;---------------------------------------------------------------------------------------------------
; Read                                                                                      $00315C
;
; The trap _Read. A positive reference number is a file, for the File Manager. A negative number is
; a driver. WRITE, Control and Status also use the second part of this routine, from IORWCS.
;
; In:    A0    the parameter block
;        D1.W  the trap word: bit 9 = immediate, bit 10 = asynchronous
; Out:   D0.W  the result. For an asynchronous call, the result comes later in ioResult, which is 1
;        until then. After an immediate call it stays 1, if no driver or error changes it
; Uses:  D0-D2, A0, A1, and what the completion routine changes
; Apple: OS/DeviceMgr.a:1281-1350
; Map:   READ
;---------------------------------------------------------------------------------------------------
Read:
        MOVE.W    ioRefNum(A0),D2
        BMI.S     Read.IORead                   ; negative: a driver
        JMP       FileRead(PC)
Read.IORead:
        MOVEM.L   D3-D5/A2-A4,-(SP)
        MOVEQ     #-$13,D0                      ; readErr, if the driver cannot read
        MOVEQ     #dReadEnable,D4
IORWCS:
        ; Here, D0 = the error if the driver does not have this function, D2 = the reference number,
        ; D4 = the bit in dCtlFlags for the function.
        MOVE.L    A0,D5
        BSR.W     MapUnit
        CMPI.B    #aWrCmd,D1                    ; only for _Read and _Write:
        BGT.S     Read.RWCSInit
        CLR.L     ioNumDone(A0)
Read.RWCSInit:
        MOVE.W    #1,ioResult(A0)               ; 1 = in progress
        MOVE.W    D1,ioTrap(A0)
        MOVE.W    #ioQType,qType(A0)
        BTST      D4,dCtlFlags(A1)              ; does the driver have this function?
        MOVEM.L   (SP)+,D3-D5/A2-A4             ; MOVEM does not change the condition codes
        BEQ.S     Read.RWCSDone                 ; no
        MOVEQ     #-$1C,D0                      ; notOpenErr
        BTST      #dOpened,dCtlFlags+1(A1)
        BEQ.S     Read.RWCSDone
        BTST      #noQueueBit,D1                ; immediate: ignore the queue
        BNE.W     DoImedIO
        BTST      #asyncTrpBit,D1               ; asynchronous: do not wait
        BNE.W     DoAsyncIO
        ; A synchronous call is an asynchronous call and a loop that waits. If interrupts are off
        ; and the driver must have them, the loop does not end.
        CLR.L     ioCompletion(A0)
        MOVE.L    A0,-(SP)
        BSR.W     DoAsyncIO
        MOVEA.L   (SP)+,A0
Read.wait:
        MOVE.W    ioResult(A0),D0
        BGT.S     Read.wait                     ; 1: in progress
        EXT.L     D0
Read.RWCSDone:
        MOVE.W    D0,ioResult(A0)
        RTS

;---------------------------------------------------------------------------------------------------
; WRITE                                                                                     $0031CC
;
; The trap _Write. It is the same as Read, but for output.
;
; In:    as Read
; Out:   as Read
; Uses:  D0-D2, A0, A1, and what the completion routine changes
; Apple: OS/DeviceMgr.a:1372-1379
; Map:   WRITE
;---------------------------------------------------------------------------------------------------
WRITE:
        MOVE.W    ioRefNum(A0),D2
        BMI.S     WRITE.IOWrite                 ; negative: a driver
        JMP       FILEWRITE(PC)
WRITE.IOWrite:
        MOVEM.L   D3-D5/A2-A4,-(SP)
        MOVEQ     #-$14,D0                      ; writErr, if the driver cannot write
        MOVEQ     #dWritEnable,D4
        BRA.S     IORWCS

;---------------------------------------------------------------------------------------------------
; Control                                                                                   $0031E0
;
; The trap _Control: sends a command to a driver. It is the same as Read, but only for drivers.
;
; In:    A0    the parameter block: ioRefNum, csCode, csParam
;        D1.W  the trap word: bit 9 = immediate, bit 10 = asynchronous
; Out:   as Read
; Uses:  D0-D2, A0, A1. The driver and the completion routine run in GoDriver, which restores the
;        other registers
; Apple: OS/DeviceMgr.a:1390-1394
; Map:   CONTROL
;---------------------------------------------------------------------------------------------------
Control:
        MOVEM.L   D3-D5/A2-A4,-(SP)
        MOVE.W    ioRefNum(A0),D2
        MOVEQ     #-$11,D0                      ; controlErr, if the driver has no control routine
        MOVEQ     #dCtlEnable,D4
        BRA.S     IORWCS

;---------------------------------------------------------------------------------------------------
; Status                                                                                    $0031EE
;
; The trap _Status: gets information from a driver. For call 1, the Device Manager gives the handle
; of the DCE. All other calls go to the driver.
;
; In:    A0    the parameter block: ioRefNum, csCode
;        D1.W  the trap word: bit 9 = immediate, bit 10 = asynchronous
; Out:   as Read. For csCode 1, csParam = the handle of the DCE
; Uses:  D0-D2, A0, A1. The driver and the completion routine run in GoDriver, which restores the
;        other registers
; Apple: OS/DeviceMgr.a:1407-1421
; Map:   STATUS
;---------------------------------------------------------------------------------------------------
Status:
        MOVEM.L   D3-D5/A2-A4,-(SP)
        MOVE.W    ioRefNum(A0),D2
        MOVE.L    A0,D5
        CMPI.W    #1,csCode(A0)
        BEQ.S     Status.RetDCEHandle
        MOVEQ     #-$12,D0                      ; statusErr, if the driver has no status routine
        MOVEQ     #dStatEnable,D4
        BRA.W     IORWCS
Status.RetDCEHandle:
        BSR.W     MapUnit
        MOVE.L    A2,csParam(A0)
        BRA.W     OpenOK

;---------------------------------------------------------------------------------------------------
; KillIO                                                                                    $003214
;
; The trap _KillIO: stops all requests of a driver. The driver gets control call 1 and must stop its
; work. Then the routine removes each request from the queue with the result abortErr.
;
; A driver must return from this call with an RTS, and not through IODone. The .Sony driver does not
; do this. See ctlKillIO.
;
; In:    A0    the parameter block: ioRefNum. The routine writes csCode
; Out:   D0.L  the result, also in ioResult
; Uses:  D0-D2, A1, and what the completion routines change
; Apple: OS/DeviceMgr.a:1435-1471
; Map:   KILLIO
;---------------------------------------------------------------------------------------------------
KillIO:
        MOVEM.L   D3-D5/A2-A4,-(SP)
        MOVE.W    ioRefNum(A0),D2
        MOVE.L    A0,D5
        BSR.W     MapUnit
        MOVE.W    #killCode,csCode(A0)
        MOVE.W    SR,-(SP)
        ORI.W     #hiIntMask,SR                 ; the queue must not change
        MOVEQ     #drvrCtl,D1
        MOVEQ     #-$11,D0                      ; controlErr
        MOVEQ     #dCtlEnable,D4
        BTST      D4,dCtlFlags(A1)
        BEQ.S     KillIO.KillFailed
        MOVEQ     #-$1C,D0                      ; notOpenErr
        BTST      #dOpened,dCtlFlags+1(A1)
        BEQ.S     KillIO.KillFailed
        BSR.W     GoDriver
        BNE.S     KillIO.KillFailed             ; the driver refuses: the queue does not change
KillIO.KillLoop:
        TST.L     dCtlQHead(A1)
        BEQ.S     KillIO.DoneKillIO
        MOVEQ     #-$1B,D0                      ; abortErr
        MOVE.W    #$2300,D1                     ; interrupts stay off in the completion routines
        BSR.W     PostCompletion
        BRA.S     KillIO.KillLoop
KillIO.DoneKillIO:
        BSR.W     DeActDrvr
        MOVEQ     #noErr,D0
KillIO.KillFailed:
        MOVE.W    (SP)+,SR                      ; also without an error
        BRA.W     OpenEnd

;---------------------------------------------------------------------------------------------------
; DrvrInstall                                                                               $003268
;
; The trap _DrvrInstall: makes a new, empty DCE for a driver and puts it in the unit table. It does
; not install the driver. It ignores the address in A0, and dCtlDriver stays 0. The caller must fill
; the DCE. OPEN does this.
;
; In:    D0.W  the reference number
;        D1.W  the trap word: bit 10 = put the DCE low in the heap, because it will stay locked
; Out:   D0.L  noErr, badUnitErr, or an error of the Memory Manager
; Uses:  D0, A0, A1
; Apple: OS/DeviceMgr.a:1490-1523
; Map:   DRVRINSTALL
;---------------------------------------------------------------------------------------------------
DrvrInstall:
        MOVEM.L   D3-D5/A2-A4,-(SP)
        MOVEA.L   A0,A3                         ; no code uses this copy
        MOVE.L    D0,D3
        BSR.S     MpUnitNum
        BMI.S     DInstRTS                      ; a bad number
        BNE.S     DrvrInstall.ClearDCE          ; the unit has a DCE: clear it and use it again
        BTST      #asyncTrpBit,D1               ; bit 10 means LOCK for this trap
        BEQ.S     DrvrInstall.allocate
        MOVEQ     #$32,D0                       ; the size of a DCE. Later systems have a larger one
        DC.W      $A440                         ; _ResrvMem ,SYS: make space low in the heap. A locked block there does not divide the free space
DrvrInstall.allocate:
        MOVEQ     #$32,D0
        DC.W      $A522                         ; _NewHandle ,SYS
        BNE.S     DInstRTS
DrvrInstall.ClearDCE:
        MOVEQ     #$31,D0                       ; 50 bytes
        MOVEA.L   (A0),A1
DrvrInstall.clearByte:
        CLR.B     (A1)+
        DBF       D0,DrvrInstall.clearByte
        MOVE.L    A0,(A2)                       ; the unit table
        MOVEA.L   (A0),A3
        BSET      #dRAMBased,dCtlFlags+1(A3)
        MOVE.W    D3,dCtlRefNum(A3)
DInstOKExit:
        MOVEQ     #noErr,D0
DInstRTS:
        MOVEM.L   (SP)+,D3-D5/A2-A4
        RTS

;---------------------------------------------------------------------------------------------------
; MpUnitNum                                                                                 $0032A6
;
; Finds the entry in the unit table for a driver reference number.
;
; In:    D0.W  the reference number
; Out:   D0.L  the handle of the DCE without its flags, 0 if the unit is empty, or badUnitErr. The
;        condition codes are those of D0
;        A0    the handle of the DCE
;        A2    the address of the entry in the unit table
; Uses:  D0, A0, A2
; Name:  Apple, DeviceMgr.a:1527
; Apple: OS/DeviceMgr.a:1525-1544
;---------------------------------------------------------------------------------------------------
MpUnitNum:
        NOT.W     D0                            ; -1 becomes 0
        BMI.S     MpUnitNum.badUnit             ; a positive number is a file
        CMP.W     UnitNtryCnt,D0
        BGE.S     MpUnitNum.badUnit             ; above the end of the unit table
        ASL.W     #2,D0                         ; 4 bytes for each unit
        MOVEA.L   UTableBase,A2
        ADDA.W    D0,A2
        MOVEA.L   (A2),A0
        MOVE.L    A0,D0
        AND.L     Lo3Bytes,D0
        RTS
MpUnitNum.badUnit:
        MOVEQ     #-$15,D0                      ; badUnitErr
        RTS

;---------------------------------------------------------------------------------------------------
; DrvrRemove                                                                                $0032C6
;
; The trap _DrvrRemove: removes a driver that is not open. It releases the DCE and, if the
; driver is a resource, also the driver. It clears the entry in the unit table. It does not call
; the close routine of the driver.
;
; In:    D0.W  the reference number
; Out:   D0.L  noErr, badUnitErr, or dRemovErr if the driver is open. An empty unit is no error
; Uses:  D0, A0, A1, and what ResErrProc changes
; Apple: OS/DeviceMgr.a:1559-1587
; Map:   DRVRREMOVE
;---------------------------------------------------------------------------------------------------
DrvrRemove:
        MOVEM.L   D3-D5/A2-A4,-(SP)
        BSR.S     MpUnitNum
        BMI.S     DInstRTS                      ; a bad number
        BEQ.S     DInstOKExit                   ; the unit is empty
        MOVEA.L   A2,A3                         ; A3 = the entry in the unit table
        MOVEA.L   D0,A2                         ; A2 = the handle of the DCE
        MOVEA.L   (A2),A1
        BTST      #dOpened,dCtlFlags+1(A1)
        BNE.S     DrvrRemove.RemovErr           ; the driver is open: error
        BTST      #dRAMBased,dCtlFlags+1(A1)
        BEQ.S     DrvrRemove.freeDCE            ; the driver is in ROM
        MOVE.L    (A1),-(SP)                    ; dCtlDriver
        _ReleaseResource
DrvrRemove.freeDCE:
        MOVEA.L   A2,A0
        DC.W      $A423                         ; _DisposHandle ,SYS
        CLR.L     (A3)
        BRA.S     DInstOKExit
DrvrRemove.RemovErr:
        MOVEQ     #-$19,D0                      ; dRemovErr
        BRA.S     DInstRTS

;---------------------------------------------------------------------------------------------------
; AddDrive                                                                                  $0032F6
;
; The trap _AddDrive: adds a drive to the drive queue. Disk drivers call this for each drive. The
; routine does not examine the number. Two drives can thus get the same number.
;
; In:    A0    the drive queue element
;        D0.L  the drive number in the high word, and the reference number of the driver in the low
;        word
; Out:   D0.L  noErr
; Uses:  D0, A1
; Apple: OS/DeviceMgr.a:1603-1607
; Map:   ADDDRIVE
;---------------------------------------------------------------------------------------------------
AddDrive:
        MOVE.L    D0,dQDrive(A0)                ; also writes dQRefNum
        LEA       DrvQHdr,A1
        JSR       Enqueue(PC)
        MOVEQ     #noErr,D0
        RTS
