; insertInQueue.s
; Puts a command at the end of the queue of a channel
; $005182-$0051DA
;
; The start of CallPascal.s also tells about this file.
;
; FAULTS. insertInQueue has a fault.

;---------------------------------------------------------------------------------------------------
; insertInQueue                                                                             $005182
;
; Puts a command at the end of the queue of a channel. The queue is a ring: an index that comes to
; its end starts again at 0.
;
; There is a fault. The routine does not keep the timer interrupt out. If OnTimeInterrupt sends the
; queue after the first change of an index and before the copy, it sends previous commands. The
; channel can then miss the new command.
;
; In:    4(SP).L  channel
;        8(SP).L  command, 8 bytes
; Out:   D0.L  0, or 1 = the queue is full
; Uses:  D0, D1, A0, A1
;---------------------------------------------------------------------------------------------------
insertInQueue:
        MOVE.L    A2,-(SP)
        MOVEA.L   8(SP),A0
        MOVEA.L   $C(SP),A1
        MOVE.W    sndQTail(A0),D0
        CMP.W     sndQHead(A0),D0               ; the free place is the oldest command
        BNE.S     insertInQueue.room
        MOVEQ     #1,D1                         ; full
        BRA.S     insertInQueue.exit
insertInQueue.room:
        CMPI.W    #-1,sndQHead(A0)
        BNE.S     insertInQueue.store           ; not empty
        ; No instruction here keeps the timer interrupt out, and its routine reads the same queue.
        MOVE.W    sndQTail(A0),sndQHead(A0)     ; this command is the next to read
        ANDI.W    #~sfEmpty,sndFlags(A0)        ; sfEmpty = 0: no emptyCmd is due
insertInQueue.store:
        MOVE.W    sndQTail(A0),D0
        ADDQ.W    #1,sndQTail(A0)
        ASL.W     #3,D0                         ; 8 bytes for each command
        LEA       sndQueue(A0),A2
        ADDA.W    D0,A2
        MOVE.L    (A1)+,(A2)+
        MOVE.L    (A1)+,(A2)+
        MOVE.W    sndQLength(A0),D0
        CMP.W     sndQTail(A0),D0
        BNE.S     insertInQueue.ok
        CLR.W     sndQTail(A0)                  ; back to the start of the ring
insertInQueue.ok:
        CLR.B     D1
insertInQueue.exit:
        MOVEQ     #0,D0
        MOVE.B    D1,D0
        MOVEA.L   (SP)+,A2
        RTS
