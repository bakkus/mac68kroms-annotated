; MFSQueue.s
; File system queue
; $0038D4-$0039B8
;
; The File Manager runs one call at a time. The call's parameter block is the queue element. A
; routine begins with a BSR here, which lifts the return address off the stack into ioCmdAddr.
; When the block reaches the head of FSQHdr and the file system is not busy, the dispatcher jumps
; to that address, so the code after the BSR is the call itself. The call ends at FSQUEUE_DONE.
;
; MFS is a flat file system. The master directory block is the block in DrMstrBlk, normally block
; 2 of the volume. It describes one directory file, not a tree of folders, and the allocation map.
; A mounted volume is a 94-byte volume control block on VCBQHdr. An open fork is a 30-byte file
; control block, addressed from FCBSPtr. The blocks in this file are the queue that those calls
; share.
;
; ToExtFS ($03F2) is the hook for an external file system. Nothing in this file reads it. A call
; for a volume that is not MFS returns extFSErr from the volume routines, and the external system
; is not entered here. ExtFSHook runs at the end of every call, before the block leaves the queue.
; FSQueueHook runs at the start. DskSwtchHook runs when a synchronous call stops with volOffLinErr.
;
; Doc:   Inside Macintosh Vol II, the File Manager
; Apple: OS/HFS/TFS.a (1994) is HFS, a different file system, and is not this queue

;---------------------------------------------------------------------------------------------------
; FSQUEUE_CLR_OFFLINE                                                                       $0038D4
;
; Enters the queue with the asynchronous bit of the trap word clear. MountVol and UnmountVol
; start here, so they always run to completion before they return.
;
; In:    D1.W  the trap word
;        A0.L  the parameter block
;        (SP)  the address of the call, as for FSQUEUE_SETUP
; Out:   falls into FSQUEUE_SETUP
; Uses:  D1
;---------------------------------------------------------------------------------------------------
FSQUEUE_CLR_OFFLINE:
        BCLR.B    #$0A,D1                       ; asyncTrpBit: this call waits
;---------------------------------------------------------------------------------------------------
; FSQUEUE_SETUP                                                                             $0038D8
;
; Queues one file call. ioResult is 1 while the call has not finished. The return address that
; the BSR pushed becomes ioCmdAddr, and qType is set to 5, the file-system queue type. A
; synchronous call has no completion routine. An asynchronous call returns as soon as it is
; queued, unless FrcSync is set, in which case it waits like a synchronous call.
;
; The wait polls ioResult. A positive result means the call is still running. volOffLinErr
; leaves DskSwtchHook on the stack when that hook is a positive address, so the RTS calls it
; with the result in D0. A hook of 0, or a negative address, is not installed.
;
; In:    A0.L  the parameter block
;        D1.W  the trap word, with bit 10 set for an asynchronous call
;        (SP).L  where the call continues
; Out:   D0.W  ioResult, for a call that waited. An asynchronous call returns 0 once it is queued
; Uses:  D0, D2, A0, A1
; Doc:   Inside Macintosh Vol II, the File Manager
; Apple: OS/HFS/TFS.a calls this FSQueue. That source is HFS and is not this code
;---------------------------------------------------------------------------------------------------
FSQUEUE_SETUP:
        MOVE.L    FSQueueHook,D2
        BLE.S     FSCall                        ; no hook, or the address is negative
        MOVEA.L   D2,A1
        JSR       (A1)
FSCall:
        MOVE.W    #1,ioResult(A0)               ; 1 = not finished
        MOVE.W    D1,ioTrap(A0)
        MOVE.L    (SP)+,ioCmdAddr(A0)           ; the call itself
        MOVE.W    #5,qType(A0)                  ; fsQType
        BTST.B    #$0A,D1                       ; asynchronous?
        BEQ.S     FSCALL_CONT
        TST.B     FrcSync
        BEQ.S     FSQUEUE_ENQUEUE               ; queued: return to the trap's caller
        BRA.S     FSQUEUE_FCALL_NOCMD           ; FrcSync: queue it and wait
FSCALL_CONT:
        CLR.L     ioCompletion(A0)
FSQUEUE_FCALL_NOCMD:
        MOVE.L    A0,-(SP)
        BSR.S     FSQUEUE_ENQUEUE
        MOVEA.L   (SP)+,A0
FSCALL_WAIT:
        MOVE.W    ioResult(A0),D0
        BGT.S     FSCALL_WAIT                   ; still positive: not finished
        CMPI.W    #$FFCB,D0                     ; volOffLinErr
        BNE.S     FSQUEUE_WAIT_NODSKHOOK
        MOVE.L    DskSwtchHook,-(SP)
        BGT.S     FSQUEUE_WAIT_NODSKHOOK        ; RTS calls a positive hook
        ADDQ.W    #4,SP
FSQUEUE_WAIT_NODSKHOOK:
        RTS
;---------------------------------------------------------------------------------------------------
; FSQUEUE_ENQUEUE                                                                           $003924
;
; Links the parameter block at the tail of FSQHdr and tries to start it. Bit 0 of FSBusy is the
; lock. The routine that gets the lock is the one that runs the call. A routine that finds the
; lock set returns 0 in D0; FSQUEUE_DONE starts the call later. Interrupts are held at level 3
; around the lock. The RTE restores the status register saved just above.
;
; In:    A0.L  the parameter block, already filled in by FSQUEUE_SETUP
; Out:   starts the call, or returns D0.L = 0 if the file system is busy
; Uses:  D0, A0, A1, and the registers of the call
;---------------------------------------------------------------------------------------------------
FSQUEUE_ENQUEUE:
        LEA       FSQHdr,A1
        JSR       Enqueue(PC)
        MOVE.W    SR,-(SP)
        ORI.W     #$0300,SR                     ; level 3: the queue is shared with completion
FSQUEUE_TRY_LOCK:
        BSET.B    #0,FSBusy
        BEQ.S     FSQUEUE_DISPATCH              ; the lock was clear
        MOVEQ     #0,D0
        RTE
FSQUEUE_DISPATCH:
        MOVE.W    (SP)+,SR
        MOVEA.L   FSQHead,A0
        MOVEA.L   ioCmdAddr(A0),A1
        MOVEM.L   D3-D7/A2-A6,-(SP)
        JSR       (A1)                          ; the call ends at FSQUEUE_DONE, not with RTS
        MOVEM.L   (SP)+,D3-D7/A2-A6
        RTS
;---------------------------------------------------------------------------------------------------
; FSQUEUE_DONE                                                                              $003954
;
; Finishes the call at the head of the queue. D0 is the result. ExtFSHook, if its address is
; positive, runs first and may still see the block on the queue. The head is then unlinked.
; A qType other than 5 is not a file call: that path raises system error 27. ioResult receives
; D0, and the TST of D0 leaves the condition codes for ioCompletion. If another call is waiting,
; the lock is taken again.
;
; In:    D0.W  the result
; Out:   ioResult of the block that just finished. D0 is 0 if the next call is only queued
; Uses:  D0, D1, A0, A1
; Apple: OS/HFS/TFS.a calls this CmdDone. That source is HFS and is not this code
;---------------------------------------------------------------------------------------------------
FSQUEUE_DONE:
        MOVE.L    ExtFSHook,D2
        BLE.S     FSQUEUE_DEQUEUE
        MOVEA.L   D2,A1
        JSR       (A1)
FSQUEUE_DEQUEUE:
        MOVE.W    SR,-(SP)
        ORI.W     #$0300,SR
        CLR.W     FSQHdr                        ; release the lock in the queue flags
        MOVEA.L   FSQHead,A0
        CMPI.W    #5,qType(A0)                  ; fsQType
        BNE.W     LG2PHYS_ERR                   ; not a file call: system error 27
        MOVE.L    (A0),FSQHead                  ; qLink of the head becomes the new head
        BNE.S     FSQUEUE_RESTORED_SR
        CLR.L     FSQTail                       ; the queue is empty
FSQUEUE_RESTORED_SR:
        MOVE.W    (SP)+,SR
        MOVE.W    D0,ioResult(A0)
        MOVE.L    ioCompletion(A0),D1
        BEQ.S     FSQUEUE_COMPLETE
        MOVEA.L   D1,A1
        TST.W     D0                            ; condition codes for the completion routine
        JSR       (A1)
FSQUEUE_COMPLETE:
        MOVE.W    SR,-(SP)
        ORI.W     #$0300,SR
        TST.L     FSQHead
        BNE.S     FSQUEUE_TRY_LOCK
        RTE
;---------------------------------------------------------------------------------------------------
; FInitQueue                                                                                $0039A0
;
; The trap _FInitQueue. Drops every queued call except the one at the head, which is the call
; in progress. The dropped calls are not completed. An empty queue is left empty.
;
; In:    none
; Out:   D0.L  0
; Uses:  D0, A0
; Doc:   Inside Macintosh Vol II, the File Manager
; Apple: OS/HFS/TFS.a FInitQueue. That source is HFS and is not this routine
;---------------------------------------------------------------------------------------------------
InitQueue:
FInitQueue:
        MOVE.W    SR,-(SP)
        ORI.W     #$0300,SR
        MOVE.L    FSQHead,D0
        BEQ.S     FSQUEUE_CHK_MORE
        MOVEA.L   D0,A0
        CLR.L     (A0)                          ; qLink = nil: nothing follows the call in progress
        MOVE.L    A0,FSQTail
FSQUEUE_CHK_MORE:
        MOVEQ     #0,D0
        RTE
