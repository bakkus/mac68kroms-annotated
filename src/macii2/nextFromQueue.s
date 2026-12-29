; nextFromQueue.s
; Takes the next command from the queue of a channel
; $0051DA-$005232
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; nextFromQueue                                                                             $0051DA
;
; Takes the next command from the queue of a channel. After the last command it marks the queue as
; empty.
;
; In:    4(SP).L  channel
;        8(SP).L  8 bytes for the command
; Out:   D0.L  0, or 1 = the queue was empty, and the command does not change
; Uses:  D0, D1, A0, A1
;---------------------------------------------------------------------------------------------------
nextFromQueue:
        MOVE.L    A2,-(SP)
        MOVEA.L   8(SP),A0
        MOVEA.L   $C(SP),A2
        CMPI.W    #-1,sndQHead(A0)
        BNE.S     nextFromQueue.found
        MOVEQ     #1,D1                         ; empty
        BRA.S     nextFromQueue.exit
nextFromQueue.found:
        MOVE.W    sndQHead(A0),D0
        ADDQ.W    #1,sndQHead(A0)
        ASL.W     #3,D0                         ; 8 bytes for each command
        LEA       sndQueue(A0),A1
        ADDA.W    D0,A1
        MOVE.L    (A1)+,(A2)+
        MOVE.L    (A1)+,(A2)+
        MOVE.W    sndQLength(A0),D0
        CMP.W     sndQHead(A0),D0
        BNE.S     nextFromQueue.compare
        CLR.W     sndQHead(A0)                  ; back to the start of the ring
nextFromQueue.compare:
        MOVE.W    sndQTail(A0),D0
        CMP.W     sndQHead(A0),D0
        BNE.S     nextFromQueue.ok              ; more commands wait
        MOVE.W    #-1,sndQHead(A0)
        ORI.W     #sfEmpty,sndFlags(A0)         ; the queue is empty now: OnTimeInterrupt sends an emptyCmd
nextFromQueue.ok:
        CLR.B     D1
nextFromQueue.exit:
        MOVEQ     #0,D0
        MOVE.B    D1,D0
        MOVEA.L   (SP)+,A2
        RTS
