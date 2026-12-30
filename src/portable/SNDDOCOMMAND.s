; SNDDOCOMMAND.s
; _SndDoCommand: puts a command at the end of the queue of a channel
; $00F8AA-$00F94A
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SNDDOCOMMAND                                                                              $00F8AA
;
; _SndDoCommand: puts a command at the end of the queue of a channel. If the channel is free, the
; timer sends the command at its next interrupt. If the queue is full, the program can wait for room
; or get an error. The wait has no end if the channel does not read its queue, for example after a
; pauseCmd.
;
; In:    4(SP).B  noWait: TRUE = give an error if the queue is full
;        6(SP).L  address of the command
;        $A(SP).L channel
; Out:   $E(SP).W 0, badChannel or queueFull
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh V, The Sound Manager, Sound Manager Routines
;---------------------------------------------------------------------------------------------------
SNDDOCOMMAND:
        LINK.W    A6,#0
        MOVEM.L   D5-D7/A3-A4,-(SP)
        MOVE.B    8(A6),D6                      ; noWait
        MOVEA.L   $A(A6),A4                     ; address of the command
        MOVEA.L   $E(A6),A3                     ; channel
        MOVE.L    A3,-(SP)
        JSR       checkChannel(PC)
        TST.B     D0
        ADDQ.L    #4,SP
        BEQ.S     SNDDOCOMMAND.insert
        MOVE.W    #badChannel,$12(A6)
        BRA.S     SNDDOCOMMAND.return
SNDDOCOMMAND.insert:
        MOVE.L    A4,-(SP)
        MOVE.L    A3,-(SP)
        JSR       insertInQueue(PC)
        MOVE.B    D0,D7                         ; D7 = 1: the queue is full
        ADDQ.L    #8,SP
        BEQ.S     SNDDOCOMMAND.start
        TST.B     D6
        BEQ.S     SNDDOCOMMAND.insert           ; try until the interrupt routine takes a command
        ; Set the alarm only if the channel does not wait for something. The timer interrupt stays
        ; out for this.
SNDDOCOMMAND.start:
        JSR       BlockInts(PC)
        MOVE.W    D0,D5
        TST.L     sndWait(A3)
        BGT.S     SNDDOCOMMAND.result           ; the alarm for the end of the wait is set
        MOVEQ     #sfPause+sfSync,D0
        AND.W     sndFlags(A3),D0
        BNE.S     SNDDOCOMMAND.result           ; a pauseCmd or a syncCmd stops the channel
        MOVE.W    sndQHead(A3),D0
        EXT.L     D0
        MOVEQ     #-1,D1
        CMP.L     D0,D1
        BEQ.S     SNDDOCOMMAND.result           ; the interrupt routine already took the command
        MOVEQ     #0,D0                         ; time 0: go on at the next interrupt
        MOVE.L    D0,-(SP)
        JSR       WriteMinTimer(PC)
        ADDQ.L    #4,SP
SNDDOCOMMAND.result:
        EXT.L     D5
        MOVE.L    D5,-(SP)
        JSR       UnBlockInts(PC)
        TST.B     D7
        ADDQ.L    #4,SP
        BEQ.S     SNDDOCOMMAND.ok
        MOVE.L    #queueFull,D0
        BRA.S     SNDDOCOMMAND.exit
SNDDOCOMMAND.ok:
        MOVEQ     #0,D0
SNDDOCOMMAND.exit:
        MOVE.W    D0,$12(A6)
SNDDOCOMMAND.return:
        MOVEM.L   -$14(A6),D5-D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDA.W    #$A,SP                        ; remove the arguments
        JMP       (A0)
        DC.B      $8C,'SNDDOCOMMAND',0          ; the name of the routine, for a debugger
        DC.W      0                             ; no constants follow the name
