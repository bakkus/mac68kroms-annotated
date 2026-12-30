; nextFromQueue.s
; Takes the next command from the queue of a channel
; $00F14E-$00F1C4
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; nextFromQueue                                                                             $00F14E
;
; Takes the next command from the queue of a channel. After the last command it marks the queue as
; empty.
;
; In:    4(SP).L  channel
;        8(SP).L  8 bytes for the command
; Out:   D0.L  0, or 1 = the queue was empty, and the 8 bytes do not change
; Uses:  D0, D1, A0, A1
;---------------------------------------------------------------------------------------------------
nextFromQueue:
        LINK.W    A6,#0
        MOVEM.L   A3-A4,-(SP)
        MOVEA.L   $C(A6),A4                     ; the place for the command
        MOVEA.L   8(A6),A3                      ; channel
        MOVE.W    sndQHead(A3),D0
        EXT.L     D0
        MOVEQ     #-1,D1
        CMP.L     D0,D1
        BNE.S     nextFromQueue.found
        MOVEQ     #1,D0                         ; empty
        BRA.S     nextFromQueue.exit
nextFromQueue.found:
        MOVE.W    sndQHead(A3),D0
        ADDQ.W    #1,sndQHead(A3)
        EXT.L     D0
        ASL.L     #3,D0                         ; 8 bytes for each command
        LEA       sndQueue(A3,D0.L),A0
        MOVEA.L   A4,A1
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.W    sndQHead(A3),D0
        CMP.W     sndQLength(A3),D0
        BNE.S     nextFromQueue.compare
        CLR.W     sndQHead(A3)                  ; back to the start of the ring
nextFromQueue.compare:
        MOVE.W    sndQHead(A3),D0
        CMP.W     sndQTail(A3),D0
        BNE.S     nextFromQueue.ok              ; more commands wait
        MOVE.W    #-1,sndQHead(A3)
        ORI.W     #sfEmpty,sndFlags(A3)         ; the queue is empty now: OnTimeInterrupt sends an emptyCmd
nextFromQueue.ok:
        MOVEQ     #0,D0
nextFromQueue.exit:
        MOVEM.L   -8(A6),A3-A4
        UNLK      A6
        RTS
        DC.B      $8D,'nextFromQueue'           ; the name of the routine, for a debugger
        DC.W      0                             ; no constants follow the name
