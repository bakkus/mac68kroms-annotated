; IOCORE.s
; Device Manager
; $0010C4-$001522
;
; The Device Manager passes _Open, _Close, _Read, _Write, _Control, _Status and _KillIO to a
; driver. A positive ioRefNum is a file, and Read, Write and Close jump to the File Manager.
; Open does the same when the name is not a driver in the unit table.
;
; UTableBase points at UnitNtryCnt handles. InitIOMgr builds that table. An empty entry is 0.
; The reference number of a driver is negative: -1 is entry 0. NOT of the reference number is
; the index.
;
; A device control entry in this ROM is 40 bytes. DrvrInstall clears 40. The fields used here:
;
;     0      dCtlDriver. A pointer when the driver is in ROM, a handle when it is in RAM
;     4      dCtlFlags. The high byte is the calls the driver accepts, and dNeedLock in bit 6
;     5      the low byte: dOpened is bit 5, dRAMBased is bit 6, drvrActive is bit 7
;     6      dCtlQueue. dCtlQHead is at 8 and dCtlQTail is at $C
;     $10    dCtlPosition
;     $14    dCtlStorage
;     $18    dCtlRefNum
;     $22    dCtlDelay, then dCtlEMask, and dCtlMenu at $26
;
; The driver header starts with flags, delay, event mask and menu. Those 8 bytes are copied
; into the DCE. The next words are the offsets of open ($8), prime ($A), control ($C),
; status ($E) and close ($10), and the Pascal name is at drvrName ($12).
;
; The parameter block is also the queue element. ioTrap is the trap word. Its low byte is
; 2 for read, 3 for write, 4 for control and 5 for status. Bit 9 of the word is the immediate
; bit and bit 10 is the asynchronous bit. ioResult is 1 while the request is running. A
; synchronous call waits until ioResult is not positive. qType is 2 for one of these requests.
;
; JFetch, JStash and JIODone are filled by JmpTblInit from the three words at the start of
; this file. Fetch and Stash share their code. Bit 15 of D0 is 0 for a fetch and 1 for a
; stash, and it is set again when ioActCount reaches ioReqCount.
;
; Doc:   Inside Macintosh Vol II, the Device Manager
; Apple: OS/DeviceMgr.a. The later source uses a 50-byte DCE and clears a positive ioResult

;---------------------------------------------------------------------------------------------------
; JFetch                                                                                    $0010CA
;
; The three words $0006, $004A and $0052 are the offsets JmpTblInit adds to $10C4. They are
; stored here as the ORI encoding and the word after it. Nothing runs the ORI. JFetch is
; $10C4+$6, which is the extension of that ORI.W: the bytes $0880,$000F are BCLR #15,D0.
; That falls into FETCH_STASH_COMMON. JStash is $10C4+$4A, the BSET after _SysError.
; JIODone is $10C4+$52, which is IODone.
;
; In:    A1    the DCE
; Out:   D0.B  the byte read from ioBuffer
;        D0.W  bit 15 set when this was the last byte. TST.W then sets N
; Uses:  D1, A2, A3
; Doc:   Inside Macintosh Vol II, the Device Manager
; Apple: OS/DeviceMgr.a
;---------------------------------------------------------------------------------------------------
INSTDISP_TAIL_PADDING:
        ORI.B     #$4A,D6                       ; word $0006, then $004A: the JFetch and JStash offsets
        ORI.W     #$0880,(A2)                   ; word $0052 is the JIODone offset. Its extension is JFetch
        DC.W      $000F                         ; bit 15. With $0880 this is BCLR #15,D0
FETCH_STASH_COMMON:
        MOVEM.L   D1/A2-A3,-(SP)
        MOVE.L    dCtlQHead(A1),D1              ; the parameter block at the head of the queue
        BEQ.S     IO_CORE_ERR                   ; the driver called Fetch with nothing queued
        MOVEA.L   D1,A3
        MOVE.L    ioActCount(A3),D1
        MOVEA.L   ioBuffer(A3),A2
        BCLR.B    #$0F,D0                       ; 0 means fetch. The Z bit distinguishes Stash
        BNE.S     FETCH_STASH_WRITE
        MOVE.B    0(A2,D1.L),D0
        BRA.S     FETCH_STASH_ADVANCE
FETCH_STASH_WRITE:
        MOVE.B    D0,0(A2,D1.L)
FETCH_STASH_ADVANCE:
        ADDQ.L    #1,D1
        MOVE.L    D1,ioActCount(A3)
        CMP.L     ioReqCount(A3),D1
        BLT.S     FETCH_STASH_EXIT
        BSET.B    #$0F,D0                       ; ioActCount reached ioReqCount
FETCH_STASH_EXIT:
        TST.W     D0                            ; N is set when bit 15 is set
        MOVEM.L   (SP)+,D1/A2-A3
        RTS

;---------------------------------------------------------------------------------------------------
; JStash                                                                                    $00110E
;
; A driver calls this through JStash to store one received byte. The BSET is the entry.
; The MOVEQ and _SysError in front of it run only when Fetch or Stash had no request:
; 14 is dsIOCoreErr. If execution comes back from _SysError, the BSET makes the shared
; code take the write path.
;
; In:    A1    the DCE
;        D0.B  the byte to store
; Out:   D0.W  bit 15 set when the request is complete
; Uses:  D1, A2, A3
; Apple: OS/DeviceMgr.a
;---------------------------------------------------------------------------------------------------
IO_CORE_ERR:
        MOVEQ     #14,D0                        ; dsIOCoreErr
        _SysError
        BSET.B    #$0F,D0                       ; JStash: 1 means store
        BRA.S     FETCH_STASH_COMMON
IOOK:
        MOVEQ     #0,D0                         ; a prime of zero bytes is noErr, and falls into IODone

;---------------------------------------------------------------------------------------------------
; IODone                                                                                    $001116
;
; A driver jumps here through JIODone when the request is finished. The head parameter
; block is completed, the driver is marked idle, and the next queued request is started.
; Bit 1 of the byte at ioTrap is bit 9 of the trap word, the immediate bit. An immediate
; request was not queued, so the dequeue is skipped.
;
; In:    A1    the DCE
;        D0.W  the result
; Out:   the result is in ioResult. A positive value is negated there
; Uses:  D0, D1, A0
; Doc:   Inside Macintosh Vol II, the Device Manager
; Apple: OS/DeviceMgr.a. The later IODone clears a positive ioResult instead of negating it
;---------------------------------------------------------------------------------------------------
IODone:
        MOVEA.L   dCtlQHead(A1),A0
        BTST.B    #1,ioTrap(A0)                 ; bit 9 of the trap: the request was immediate
        BNE.S     UNLOCK_DRV_CHECK
        MOVE.W    SR,-(SP)
        MOVE.W    SR,D1                         ; the completion routine is called at this level
        ORI.W     #$0300,SR
        BSR.S     CLEAR_DRV_BUSY
        BSR.S     DEQUEUE_IOREQ
        TST.L     dCtlQHead(A1)
        BNE.S     DISPATCH_NEXT_REQ             ; start the request that is now at the head
        RTE
CLEAR_DRV_BUSY:
        BCLR.B    #7,dCtlFlags+1(A1)            ; drvrActive
UNLOCK_DRV_CHECK:
        BTST.B    #6,dCtlFlags(A1)              ; dNeedLock: leave the driver and the DCE locked
        BNE.S     UNLOCK_DRV_DONE
        MOVEA.L   (A1),A0                       ; dCtlDriver, the handle or the ROM pointer
        BCLR.B    #7,(A0)                       ; the lock bit of that master pointer
        MOVEA.L   SysZone,A0
        ADDA.L    -4(A1),A0                     ; the long before the block is its master-pointer offset
        BCLR.B    #7,(A0)                       ; unlock the DCE
UNLOCK_DRV_DONE:
        RTS

;---------------------------------------------------------------------------------------------------
; DEQUEUE_IOREQ                                                                             $001158
;
; Takes the head request off dCtlQueue. The block must have qType 2. A result that is
; still positive is negated in ioResult: Read waits while ioResult is greater than 0,
; so a positive code would never look finished. The completion routine, if ioCompletion
; is not nil, is called with A1 pointing at it and D0 still the value IODone received.
;
; In:    A0    the parameter block
;        A1    the DCE
;        D0.W  the result
;        D1.W  the status register to restore before the completion
; Out:   the block is unlinked. ioResult holds the result
; Uses:  D1, A0
;---------------------------------------------------------------------------------------------------
DEQUEUE_IOREQ:
        MOVEA.L   dCtlQHead(A1),A0
        CMPI.W    #2,qType(A0)                  ; ioQType
        BNE.S     IO_CORE_ERR
        MOVE.L    (A0),dCtlQHead(A1)            ; qLink of the block becomes the new head
        BNE.S     DEQUEUE_RESTORE_SR
        CLR.L     dCtlQTail(A1)
DEQUEUE_RESTORE_SR:
        MOVE.W    D1,SR
        MOVE.W    D0,ioResult(A0)
        BLE.S     DEQUEUE_CHK_COMPL
        NEG.W     ioResult(A0)
DEQUEUE_CHK_COMPL:
        MOVE.L    ioCompletion(A0),D1
        BEQ.S     DEQUEUE_DONE
        MOVE.L    A1,-(SP)
        MOVEA.L   D1,A1
        TST.W     D0
        JSR       (A1)
        MOVEA.L   (SP)+,A1
DEQUEUE_DONE:
        RTS

;---------------------------------------------------------------------------------------------------
; ENQUEUE_IOREQ                                                                             $00118C
;
; Appends the caller's parameter block to dCtlQueue and marks the driver active. If it
; was already active, D0 is 0 and RTE returns to the trap. The SR pushed just above is
; the word RTE pops. If the driver was idle, the status register is restored and the
; head request is started.
;
; In:    A0    the parameter block, for START_HEAD_IOPARAM
;        A1    the DCE
; Out:   D0.W  0 when the driver was already active
; Uses:  D0, D1
;---------------------------------------------------------------------------------------------------
ENQUEUE_IOREQ:
        MOVE.L    A1,D1
        LEA       dCtlQueue(A1),A1
        JSR       Enqueue(PC)
        MOVEA.L   D1,A1
        MOVE.W    SR,-(SP)
        ORI.W     #$0300,SR
DISPATCH_NEXT_REQ:
        BSET.B    #7,dCtlFlags+1(A1)            ; drvrActive. Z is set when it was idle
        BEQ.S     START_HEAD_REQ
        MOVEQ     #0,D0
        RTE
START_HEAD_REQ:
        MOVE.W    (SP)+,SR
        MOVEA.L   dCtlQHead(A1),A0
START_HEAD_IOPARAM:
        MOVEQ     #12,D1                        ; drvrCtl, the control offset in the header
        CMPI.B    #4,ioTrap+1(A0)
        BEQ.S     CALL_DRV_ENTRY
        MOVEQ     #14,D1                        ; drvrStatus
        CMPI.B    #5,ioTrap+1(A0)
        BEQ.S     CALL_DRV_ENTRY
        TST.L     ioReqCount(A0)
        BEQ.W     IOOK                          ; nothing to move
        MOVE.W    ioPosMode(A0),D0
        MOVE.L    ioPosOffset(A0),D1
        ROXR.B    #2,D0                         ; N becomes bit 0, C becomes bit 1
        BPL.S     IO_PRIME_ENTRY                ; bit 0 clear: leave dCtlPosition alone
        BCC.S     IO_SET_POSITION               ; bit 0 set, bit 1 clear: position = offset
        ADD.L     dCtlPosition(A1),D1           ; both set: add the offset to the position
IO_SET_POSITION:
        MOVE.L    D1,dCtlPosition(A1)
IO_PRIME_ENTRY:
        MOVEQ     #10,D1                        ; drvrPrime

;---------------------------------------------------------------------------------------------------
; CALL_DRV_ENTRY                                                                            $0011E4
;
; Calls one routine of the driver. D1 is the offset of that routine's word in the header.
; A nil dCtlDriver returns -22 in ioResult. A RAM driver is locked, and _LoadResource
; reloads it when the handle is empty. ResErr is returned in ioResult when the load fails.
; The high byte of a master pointer is flags, so the address passed to the routine is the
; pointer with that byte cleared. D0 is 0 on entry to the driver.
;
; In:    A0    the parameter block
;        A1    the DCE
;        D1.W  8 open, 10 prime, 12 control, 14 status, or 16 close
; Out:   D0.W  the driver's result, or the error from this routine
; Uses:  D0-D1, D3-D7, A2-A6
;---------------------------------------------------------------------------------------------------
CALL_DRV_ENTRY:
        MOVE.L    (A1),D0                       ; dCtlDriver
        BNE.S     CALL_DRV_LOCK
        MOVEQ     #-22,D0
        MOVE.W    D0,ioResult(A0)
        RTS
CALL_DRV_LOCK:
        MOVEM.L   D3-D7/A1-A6,-(SP)
        MOVEA.L   (A1),A2
        BTST.B    #6,dCtlFlags+1(A1)            ; dRAMBased
        BEQ.S     CALL_DRV_EXEC                 ; a ROM driver is a pointer
        MOVEA.L   SysZone,A3
        ADDA.L    -4(A1),A3                     ; master pointer of the DCE
        BSET.B    #7,(A3)                       ; lock the DCE
        TST.L     (A2)
        BNE.S     CALL_DRV_LOCK_HDL
        MOVE.L    A2,-(SP)
        _LoadResource
        MOVE.W    ResErr,D0
        BNE.S     CALL_DRV_LOADFAIL
CALL_DRV_LOCK_HDL:
        BSET.B    #7,(A2)                       ; lock the driver
        MOVE.L    (A2),-(SP)
        CLR.B     (SP)                          ; drop the flag byte of the master pointer
        MOVEA.L   (SP)+,A2
CALL_DRV_EXEC:
        MOVE.W    0(A2,D1.W),D1                 ; offset of the routine
        MOVEQ     #0,D0
        JSR       0(A2,D1.W)
        BRA.S     CALL_DRV_EXIT
CALL_DRV_LOADFAIL:
        MOVE.W    D0,ioResult(A0)
CALL_DRV_EXIT:
        MOVEM.L   (SP)+,D3-D7/A1-A6
        RTS

;---------------------------------------------------------------------------------------------------
; LOOKUP_UNIT                                                                               $001238
;
; Turns a negative reference number in D2 into a DCE. NOT of the reference number is the
; unit index. A positive result, an index past UnitNtryCnt, or an empty slot returns -21
; through UNIT_EMPTY_ERR. That exit pops D0, D3-D5 and A2-A3. The prologues that call
; LOOKUP_UNIT pushed D3-D5 and A2-A3. A handle whose master pointer is nil is dsIOCoreErr.
;
; In:    D2.W  the reference number
; Out:   A1    the DCE
;        A2    the handle
;        D2    the DCE pointer, also left in A1
; Uses:  D2, A1, A2
;---------------------------------------------------------------------------------------------------
LOOKUP_UNIT:
        NOT.W     D2
        BMI.S     UNIT_EMPTY_ERR
        CMP.W     UnitNtryCnt,D2
        BGE.S     UNIT_EMPTY_ERR
        ASL.W     #2,D2
        MOVEA.L   UTableBase,A1
        MOVE.L    0(A1,D2.W),D2
        BEQ.S     UNIT_EMPTY_ERR
        MOVEA.L   D2,A2
        MOVE.L    (A2),D2
        BEQ.W     IO_CORE_ERR
        MOVEA.L   D2,A1
        RTS
UNIT_EMPTY_ERR:
        MOVEM.L   (SP)+,D0/D3-D5/A2-A3
        MOVEQ     #-21,D0                       ; badUnitErr
        RTS

;---------------------------------------------------------------------------------------------------
; Open                                                                                      $001262
;
; Opens a driver, or a file when no driver has this name. D1 on entry is the trap word and
; is stored in ioTrap. SysMap negative skips the resource lookup and scans the unit table.
; Otherwise the Pascal name at ioFileName is looked up as a 'DRVR' resource. ResErr after
; _GetNamedResource returns that error. The resource id is complemented to make the
; reference number, and _DrvrInstall runs when that unit slot is empty.
;
; The new DCE takes dCtlDriver from the resource handle, then the flags, the delay and
; event mask, and the menu from the driver header. dRAMBased is set and drvrActive is
; cleared. The scan that follows compares ioFileName with drvrName of the first nine
; unit-table entries and ignores entries with dRAMBased set. No match jumps to FileOpen.
;
; Permission uses bits 0 and 1 of ioPermssn against the enable byte in dCtlFlags. A request
; the driver does not allow returns -23. dOpened already set returns noErr without calling
; the driver. Otherwise open, at offset 8, is called. A driver with dNeedLock stays locked.
;
; In:    A0    the parameter block
;        D1.W  the trap word
; Out:   D0.W  the result
;        ioRefNum  the driver's reference number
; Uses:  D1-D5, A1-A3
; Doc:   Inside Macintosh Vol II, the Device Manager
; Apple: OS/DeviceMgr.a
;---------------------------------------------------------------------------------------------------
Open:
        MOVEM.L   D3-D5/A2-A3,-(SP)
        MOVE.L    A0,D5
        MOVE.W    D1,ioTrap(A0)
        TST.W     SysMap
        BMI.S     OPEN_SCAN_UNIT_TBL            ; no resource map: look only in the unit table
        SUBQ.W    #4,SP
        MOVE.L    #$44525652,-(SP)              ; 'DRVR'
        MOVEA.L   ioFileName(A0),A3
        MOVE.L    A3,-(SP)
        _GetNamedResource
        MOVE.L    (SP)+,D3
        BEQ.S     OPEN_SCAN_UNIT_TBL
        MOVE.W    ResErr,D0
        BNE.S     OPEN_CHK_INSTALL
        LINK.W    A6,#-$10E
        MOVE.L    D3,-(SP)
        PEA       -4(A6)
        PEA       -8(A6)
        PEA       -$10E(A6)
        _GetResInfo
        MOVE.W    -4(A6),D4                     ; the resource id
        NOT.W     D4                            ; the reference number
        UNLK      A6
        MOVE.W    D4,D0
        BSR.W     LOOKUP_UNIT_SLOT
        BNE.S     OPEN_INIT_DCE                 ; the slot already has a DCE
        MOVE.W    D4,D0
        _DrvrInstall
OPEN_CHK_INSTALL:
        BNE.W     OPEN_EXIT
OPEN_INIT_DCE:
        MOVE.W    D4,D2
        BSR.W     LOOKUP_UNIT
        MOVE.L    D3,(A1)                       ; dCtlDriver, the resource handle
        MOVEA.L   D3,A0
        MOVEA.L   (A0),A0
        MOVE.W    (A0)+,dCtlFlags(A1)
        MOVE.L    (A0)+,dCtlDelay(A1)           ; delay and dCtlEMask
        MOVE.W    (A0)+,dCtlMenu(A1)
        BCLR.B    #7,dCtlFlags+1(A1)            ; drvrActive
        BSET.B    #6,dCtlFlags+1(A1)            ; dRAMBased
        BRA.S     OPEN_LOCK_DRIVER
OPEN_SCAN_UNIT_TBL:
        MOVEA.L   D5,A0
        MOVEA.L   UTableBase,A3
        MOVEQ     #9,D2                         ; nine entries, then FileOpen
        MOVEQ     #-1,D4
OPEN_SCAN_NEXT_ENTRY:
        MOVE.L    (A3)+,D0
        BEQ.S     OPEN_SCAN_NEXT
        MOVEA.L   D0,A2
        MOVE.L    (A2),D0
        BEQ.S     OPEN_SCAN_NEXT
        MOVEA.L   D0,A1
        BTST.B    #6,dCtlFlags+1(A1)            ; skip a RAM driver
        BNE.S     OPEN_SCAN_NEXT
        MOVEM.L   A0-A1,-(SP)
        MOVEA.L   ioFileName(A0),A0
        MOVEA.L   (A1),A1                       ; dCtlDriver, a pointer for a ROM driver
        LEA       drvrName(A1),A1
        MOVEQ     #0,D0
        MOVE.B    (A0)+,D0
        SWAP      D0
        MOVE.B    (A1)+,D0
        _CmpString
        MOVEM.L   (SP)+,A0-A1
        BEQ.S     OPEN_LOCK_DRIVER
OPEN_SCAN_NEXT:
        SUBQ.W    #1,D4                         ; the next more-negative reference number
        SUBQ.W    #1,D2
        BGT.S     OPEN_SCAN_NEXT_ENTRY
        MOVE.W    ioTrap(A0),D1
        MOVEM.L   (SP)+,D3-D5/A2-A3
        JMP       FileOpen(PC)
OPEN_LOCK_DRIVER:
        BTST.B    #6,dCtlFlags(A1)              ; dNeedLock
        BEQ.S     OPEN_CHK_PERM
        MOVEQ     #8,D0
        SWAP      D0                            ; $00080000 for _CompactMem
        _CompactMem
        MOVEA.L   (A1),A0
        BSET.B    #7,(A0)                       ; lock the driver
        BSET.B    #7,(A2)                       ; lock the DCE handle
OPEN_CHK_PERM:
        MOVEA.L   D5,A0
        MOVE.W    D4,ioRefNum(A0)
        MOVEQ     #-23,D0                       ; openErr if the permission is not allowed
        MOVE.B    dCtlFlags(A1),D1
        MOVE.W    D1,D2
        OR.B      ioPermssn(A0),D1
        EOR.B     D2,D1
        ANDI.B    #3,D1                         ; read and write permission against the enable bits
        BNE.S     OPEN_EXIT
        BSET.B    #5,dCtlFlags+1(A1)            ; dOpened. Already open: return noErr
        BNE.S     OPEN_RET_NOERR
        MOVEQ     #8,D1                         ; drvrOpen
        BSR.W     CALL_DRV_ENTRY
        BTST.B    #6,dCtlFlags(A1)              ; dNeedLock stays locked
        BNE.S     OPEN_RET_NOERR
        MOVEQ     #0,D0
OPEN_UNLOCK_RAM:
        MOVEA.L   (A1),A0
        BCLR.B    #7,(A0)
        BCLR.B    #7,(A2)
OPEN_EXIT:
        MOVEM.L   (SP)+,D3-D5/A2-A3
        RTS
OPEN_RET_NOERR:
        MOVEQ     #0,D0
        BRA.S     OPEN_EXIT

;---------------------------------------------------------------------------------------------------
; Close                                                                                     $00138A
;
; A positive ioRefNum goes to FileClose. A driver that is not open returns noErr. Otherwise
; this waits until drvrActive clears, calls close at offset 16, clears dOpened, and unlocks
; a driver that is allowed to move.
;
; In:    A0    the parameter block
; Out:   D0.W  the result
; Uses:  D1, D2, D3-D5, A1-A3
; Doc:   Inside Macintosh Vol II, the Device Manager
;---------------------------------------------------------------------------------------------------
Close:
        MOVE.W    ioRefNum(A0),D2
        BMI.S     CLOSE_DEVICE
        JMP       FileClose(PC)
CLOSE_DEVICE:
        MOVEM.L   D3-D5/A2-A3,-(SP)
        BSR.W     LOOKUP_UNIT
        BTST.B    #5,dCtlFlags+1(A1)            ; dOpened
        BEQ.S     OPEN_RET_NOERR
CLOSE_WAIT_BUSY:
        BTST.B    #7,dCtlFlags+1(A1)            ; drvrActive
        BNE.S     CLOSE_WAIT_BUSY
        MOVEQ     #16,D1                        ; drvrClose
        BSR.W     CALL_DRV_ENTRY
        BCLR.B    #5,dCtlFlags+1(A1)
        BRA.S     OPEN_UNLOCK_RAM

;---------------------------------------------------------------------------------------------------
; Read                                                                                      $0013BA
;
; A positive ioRefNum goes to the File Manager. A driver is checked for dReadEnable, bit 0
; of dCtlFlags. The low byte of D1 is the trap from the dispatcher. Read and write clear
; ioActCount; control and status do not. ioResult is set to 1, qType to 2, and ioTrap to D1.
;
; Bit 9 of D1 starts the driver immediately and does not queue. Bit 10 queues and returns.
; Neither bit queues, clears ioCompletion, and waits until ioResult is not positive.
; -19 is returned when the driver does not accept a read, and -28 when it is not open.
;
; In:    A0    the parameter block
;        D1.W  the trap word
; Out:   D0.W  ioResult, once a synchronous call has finished
; Uses:  D2, D4, A1
; Doc:   Inside Macintosh Vol II, the Device Manager
;---------------------------------------------------------------------------------------------------
Read:
        MOVE.W    ioRefNum(A0),D2
        BMI.S     READ_DEVICE
        JMP       L_mFileRead(PC)
READ_DEVICE:
        MOVEM.L   D3-D5/A2-A3,-(SP)
        MOVEQ     #-19,D0                       ; readErr
        MOVEQ     #0,D4                         ; dReadEnable
DEVIO_COMMON:
        BSR.W     LOOKUP_UNIT
        CMPI.B    #3,D1                         ; read or write
        BGT.S     DEVIO_SET_INPROGRESS
        CLR.L     ioActCount(A0)
DEVIO_SET_INPROGRESS:
        MOVE.W    #1,ioResult(A0)
        MOVE.W    D1,ioTrap(A0)
        MOVE.W    #2,qType(A0)                  ; ioQType
        BTST.L    D4,dCtlFlags(A1)              ; the enable bit selected by D4
        MOVEM.L   (SP)+,D3-D5/A2-A3
        BEQ.S     DEVIO_STORE_RESULT
        MOVEQ     #-28,D0                       ; notOpenErr
        BTST.B    #5,dCtlFlags+1(A1)            ; dOpened
        BEQ.S     DEVIO_STORE_RESULT
        BTST.B    #9,D1                         ; immediate: do not queue
        BNE.W     START_HEAD_IOPARAM
        BTST.B    #$0A,D1                       ; asynchronous
        BNE.W     ENQUEUE_IOREQ
        CLR.L     ioCompletion(A0)
        MOVE.L    A0,-(SP)
        BSR.W     ENQUEUE_IOREQ
        MOVEA.L   (SP)+,A0
DEVIO_POLL_RESULT:
        MOVE.W    ioResult(A0),D0
        BGT.S     DEVIO_POLL_RESULT
DEVIO_STORE_RESULT:
        RTS

;---------------------------------------------------------------------------------------------------
; Write                                                                                     $001422
;
; The write side of Read. A positive ioRefNum goes to FileWrite. D4 selects dWritEnable,
; and -20 is the error when the driver does not accept a write.
;
; In:    A0    the parameter block
;        D1.W  the trap word
; Out:   D0.W  the result
; Uses:  D2, D4, A1
;---------------------------------------------------------------------------------------------------
Write:
        MOVE.W    ioRefNum(A0),D2
        BMI.S     WRITE_DEVICE
        JMP       FileWrite(PC)
WRITE_DEVICE:
        MOVEM.L   D3-D5/A2-A3,-(SP)
        MOVEQ     #-20,D0                       ; writErr
        MOVEQ     #1,D4                         ; dWritEnable
        BRA.S     DEVIO_COMMON

;---------------------------------------------------------------------------------------------------
; Control                                                                                   $001436
;
; Control always has a driver reference number. D4 selects dCtlEnable. -17 is controlErr.
;
; In:    A0    the parameter block
;        D1.W  the trap word
; Out:   D0.W  the result
; Uses:  D2, D4, A1
;---------------------------------------------------------------------------------------------------
Control:
        MOVEM.L   D3-D5/A2-A3,-(SP)
        MOVE.W    ioRefNum(A0),D2
        MOVEQ     #-17,D0                       ; controlErr
        MOVEQ     #2,D4                         ; dCtlEnable
        BRA.S     DEVIO_COMMON

;---------------------------------------------------------------------------------------------------
; Status                                                                                    $001444
;
; csCode 1 does not call the driver. It returns the DCE handle in csParam and noErr.
; Any other code selects dStatEnable and uses the common path. -18 is statusErr.
;
; In:    A0    the parameter block
;        D1.W  the trap word
; Out:   D0.W  the result
;        csParam  the DCE handle, when csCode is 1
; Uses:  D2, D4, A1, A2
;---------------------------------------------------------------------------------------------------
Status:
        MOVEM.L   D3-D5/A2-A3,-(SP)
        MOVE.W    ioRefNum(A0),D2
        CMPI.W    #1,csCode(A0)
        BEQ.S     STATUS_GET_DCE
        MOVEQ     #-18,D0                       ; statusErr
        MOVEQ     #3,D4                         ; dStatEnable
        BRA.W     DEVIO_COMMON
STATUS_GET_DCE:
        BSR.W     LOOKUP_UNIT
        MOVE.L    A2,csParam(A0)                ; the handle from the unit table
        BRA.W     OPEN_RET_NOERR

;---------------------------------------------------------------------------------------------------
; KillIO                                                                                    $001468
;
; Sets csCode to 1 and calls the driver's control routine. A nonzero result from the driver
; is returned as it is. A zero result drains dCtlQueue. Each block is completed with -27
; and with $2300 in D1, which DEQUEUE_IOREQ writes to the status register: supervisor, and
; the interrupt mask at 3. The driver is then marked idle.
;
; In:    A0    the parameter block
; Out:   D0.W  the result
; Uses:  D1, D2, A1
; Doc:   Inside Macintosh Vol II, the Device Manager
;---------------------------------------------------------------------------------------------------
KillIO:
        MOVEM.L   D3-D5/A2-A3,-(SP)
        MOVE.W    ioRefNum(A0),D2
        BSR.W     LOOKUP_UNIT
        MOVE.W    #1,csCode(A0)
        MOVE.W    SR,-(SP)
        ORI.W     #$0300,SR
        MOVEQ     #12,D1                        ; drvrCtl
        BSR.W     CALL_DRV_ENTRY
        BNE.S     KILLIO_RESTORE_SR
KILLIO_DRAIN_QUEUE:
        TST.L     dCtlQHead(A1)
        BEQ.S     KILLIO_DONE
        MOVEQ     #-27,D0                       ; abortErr
        MOVE.W    #$2300,D1                     ; supervisor, interrupt mask 3
        BSR.W     DEQUEUE_IOREQ
        BRA.S     KILLIO_DRAIN_QUEUE
KILLIO_DONE:
        BSR.W     CLEAR_DRV_BUSY
        MOVEQ     #0,D0
KILLIO_RESTORE_SR:
        MOVE.W    (SP)+,SR
        BRA.W     OPEN_EXIT

;---------------------------------------------------------------------------------------------------
; DrvrInstall                                                                               $0014A6
;
; Installs a driver that is already in memory. A0 is the driver and D0 is the reference
; number. An empty unit slot is given a 40-byte DCE from the system heap. The trap word
; $A522 is _NewHandle with the system-heap bit set; D0 is the size. The 40 bytes are
; cleared, the handle is stored in the unit table, and dRAMBased and dCtlRefNum are set.
; A slot that is already occupied is cleared and reused. The allocate error returns in D0.
;
; In:    A0    the driver
;        D0.W  the reference number
; Out:   D0.W  0, or the result of _NewHandle
; Uses:  D3, A0, A2, A3
; Doc:   Inside Macintosh Vol II, the Device Manager
; Apple: OS/DeviceMgr.a. The later install allocates a larger DCE
;---------------------------------------------------------------------------------------------------
DrvrInstall:
        MOVEM.L   D3-D5/A2-A3,-(SP)
        MOVEA.L   A0,A3
        MOVE.L    D0,D3
        BSR.S     LOOKUP_UNIT_SLOT
        BNE.S     DRVRINST_ZERO_DCE             ; the slot already has a handle
        MOVEQ     #40,D0                        ; this ROM's DCE is 40 bytes
        DC.W      $A522                         ; _NewHandle, system heap
        BNE.S     DRVRINST_EXIT
DRVRINST_ZERO_DCE:
        MOVEQ     #39,D0
        MOVEA.L   (A0),A1
DRVRINST_ZERO_LOOP:
        CLR.B     (A1)+
        DBF       D0,DRVRINST_ZERO_LOOP
        MOVE.L    A0,(A2)                       ; the handle, into the unit table
        MOVEA.L   (A0),A3
        BSET.B    #6,dCtlFlags+1(A3)            ; dRAMBased
        MOVE.W    D3,dCtlRefNum(A3)
DRVRINST_RET_NOERR:
        MOVEQ     #0,D0
DRVRINST_EXIT:
        MOVEM.L   (SP)+,D3-D5/A2-A3
        RTS
LOOKUP_UNIT_SLOT:
        NOT.W     D0
        BMI.S     DRVRINST_BAD_REFNUM
        CMP.W     UnitNtryCnt,D0
        BGE.S     DRVRINST_BAD_REFNUM
        ASL.W     #2,D0
        MOVEA.L   UTableBase,A2
        ADDA.W    D0,A2
        MOVEA.L   (A2),A0
        MOVE.L    A0,D0                         ; Z when the slot is empty
        RTS
DRVRINST_BAD_REFNUM:
        BRA.W     UNIT_EMPTY_ERR

;---------------------------------------------------------------------------------------------------
; DrvrRemove                                                                                $0014F4
;
; Removes a driver. An empty slot returns noErr. dOpened set returns -25 and leaves the
; driver in the table. A RAM driver is passed to _ReleaseResource. The DCE handle is
; disposed and the unit-table entry is cleared.
;
; In:    D0.W  the reference number
; Out:   D0.W  the result
; Uses:  A0-A3
; Doc:   Inside Macintosh Vol II, the Device Manager
;---------------------------------------------------------------------------------------------------
DrvrRemove:
        MOVEM.L   D3-D5/A2-A3,-(SP)
        BSR.S     LOOKUP_UNIT_SLOT
        BEQ.S     DRVRINST_RET_NOERR
        MOVEA.L   A2,A3                         ; the unit-table slot
        MOVEA.L   D0,A2                         ; the DCE handle
        MOVEA.L   (A2),A1
        BTST.B    #5,dCtlFlags+1(A1)            ; dOpened
        BNE.S     DRVRREMOVE_STILL_OPEN
        BTST.B    #6,dCtlFlags+1(A1)            ; dRAMBased
        BEQ.S     DRVRREMOVE_FREE_DCE
        MOVE.L    (A1),-(SP)                    ; dCtlDriver
        _ReleaseResource
DRVRREMOVE_FREE_DCE:
        MOVEA.L   A2,A0
        _DisposHandle
        CLR.L     (A3)
        BRA.S     DRVRINST_RET_NOERR
DRVRREMOVE_STILL_OPEN:
        MOVEQ     #-25,D0                       ; still open
        BRA.S     DRVRINST_EXIT
