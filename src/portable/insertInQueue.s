; insertInQueue.s
; Puts a command at the end of the queue of a channel
; $00F0BE-$00F14E
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; insertInQueue                                                                             $00F0BE
;
; Puts a command at the end of the queue of a channel. The queue is a ring: an index that comes to
; its end starts again at 0. The routine keeps the timer interrupt out, because its handler reads
; the same queue.
;
; In:    4(SP).L  channel
;        8(SP).L  command, 8 bytes
; Out:   D0.L  0, or 1 = the queue is full
; Uses:  D0, D1, A0, A1
;---------------------------------------------------------------------------------------------------
insertInQueue:
        LINK.W    A6,#0
        MOVEM.L   D7/A3-A4,-(SP)
        MOVEA.L   $C(A6),A4                     ; command
        MOVEA.L   8(A6),A3                      ; channel
        JSR       BlockInts(PC)
        MOVE.W    D0,D7                         ; the old status register
        MOVE.W    sndQHead(A3),D0
        CMP.W     sndQTail(A3),D0               ; the free place is the oldest command
        BNE.S     insertInQueue.room
        EXT.L     D7
        MOVE.L    D7,-(SP)
        JSR       UnBlockInts(PC)
        MOVEQ     #1,D0                         ; full
        ADDQ.L    #4,SP
        BRA.S     insertInQueue.exit
insertInQueue.room:
        MOVE.W    sndQHead(A3),D0
        EXT.L     D0
        MOVEQ     #-1,D1
        CMP.L     D0,D1
        BNE.S     insertInQueue.store           ; not empty
        MOVE.W    sndQTail(A3),sndQHead(A3)     ; this command is the next to read
        ANDI.W    #~sfEmpty,sndFlags(A3)        ; no emptyCmd is due
insertInQueue.store:
        MOVE.W    sndQTail(A3),D0
        ADDQ.W    #1,sndQTail(A3)
        EXT.L     D0
        ASL.L     #3,D0                         ; 8 bytes for each command
        LEA       sndQueue(A3,D0.L),A0
        MOVEA.L   A4,A1
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (A1)+,(A0)+
        MOVE.W    sndQTail(A3),D0
        CMP.W     sndQLength(A3),D0
        BNE.S     insertInQueue.ok
        CLR.W     sndQTail(A3)                  ; back to the start of the ring
insertInQueue.ok:
        EXT.L     D7
        MOVE.L    D7,-(SP)
        JSR       UnBlockInts(PC)
        MOVEQ     #0,D0
        ADDQ.L    #4,SP
insertInQueue.exit:
        MOVEM.L   -$C(A6),D7/A3-A4
        UNLK      A6
        RTS
        DC.B      $8D,'insertInQueue'           ; the name of the routine, for a debugger
        DC.W      0                             ; no constants follow the name
