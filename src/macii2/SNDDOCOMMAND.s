; SNDDOCOMMAND.s
; _SndDoCommand: puts a command at the end of the queue of a channel
; $005782-$005808
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SNDDOCOMMAND                                                                              $005782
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
; Uses:  D0-D2, A0, A1
; Doc:   Inside Macintosh V, The Sound Manager, Sound Manager Routines
;---------------------------------------------------------------------------------------------------
SNDDOCOMMAND:
        MOVEM.L   D3-D4/A2,-(SP)
        MOVEA.L   $16(SP),A2                    ; channel
        MOVE.L    $12(SP),D4                    ; address of the command
        MOVE.B    $10(SP),D3                    ; noWait
        MOVE.L    A2,-(SP)
        JSR       checkChannel(PC)
        MOVE.B    D0,D0                         ; test the result, a byte
        ADDQ.L    #4,SP
        BEQ.S     SNDDOCOMMAND.good
        MOVE.W    #badChannel,D0
        BRA.W     SNDDOCOMMAND.exit
SNDDOCOMMAND.good:
        MOVEQ     #0,D2
        TST.B     D3
        SEQ       D2
        NEG.B     D2                            ; D2 = 1: wait for room
SNDDOCOMMAND.insert:
        MOVE.L    D4,-(SP)
        MOVE.L    A2,-(SP)
        JSR       insertInQueue(PC)
        MOVE.B    D0,D3                         ; D3 = 1: the queue is full
        ADDQ.L    #8,SP
        BEQ.S     SNDDOCOMMAND.start
        TST.L     D2
        BNE.W     SNDDOCOMMAND.insert           ; try until the interrupt routine takes a command
        ; Start the timer only if the channel does not wait for something.
SNDDOCOMMAND.start:
        TST.L     sndWait(A2)
        BGT.W     SNDDOCOMMAND.result           ; the alarm for the end of the wait is set
        MOVE.W    sndFlags(A2),D0
        EXT.L     D0
        MOVEQ     #sfPause+sfSync,D1
        AND.L     D1,D0
        BNE.S     SNDDOCOMMAND.result           ; a pauseCmd or a syncCmd stops the channel
        CMPI.W    #-1,sndQHead(A2)
        BEQ.W     SNDDOCOMMAND.result           ; the interrupt routine already took the command
        CLR.L     -(SP)                         ; time 0: go on at the next interrupt
        JSR       WriteMinTimer(PC)
        ADDQ.L    #4,SP
SNDDOCOMMAND.result:
        TST.B     D3
        BEQ.S     SNDDOCOMMAND.ok
        MOVE.L    #queueFull,D0
        BRA.S     SNDDOCOMMAND.exit
SNDDOCOMMAND.ok:
        MOVEQ     #0,D0
SNDDOCOMMAND.exit:
        MOVE.W    D0,$1A(SP)                    ; the result, above the saved registers
        MOVEM.L   (SP)+,D3-D4/A2
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDA.L    #$A,SP                        ; remove the arguments
        JMP       (A0)
