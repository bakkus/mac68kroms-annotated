; processNextCommand.s
; Takes the next command from the queue of a channel and sends it
; $00541A-$005452
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; processNextCommand                                                                        $00541A
;
; Takes the next command from the queue of a channel and sends it.
;
; In:    4(SP).L  channel
; Out:   D0.L  0, or 1 = the queue is empty
; Uses:  D0, D1, A0, A1
;---------------------------------------------------------------------------------------------------
processNextCommand:
        LINK.W    A6,#-8
        MOVE.L    D2,-(SP)
        MOVE.L    8(A6),D2
        PEA       pnCmd(A6)
        MOVE.L    D2,-(SP)
        JSR       nextFromQueue(PC)
        MOVE.B    D0,D0                         ; test the result, a byte
        ADDQ.L    #8,SP
        BEQ.S     processNextCommand.send
        MOVEQ     #1,D1                         ; the queue is empty
        BRA.S     processNextCommand.exit
processNextCommand.send:
        PEA       pnCmd(A6)
        MOVE.L    D2,-(SP)
        JSR       processCommand(PC)
        CLR.B     D1
        ADDQ.L    #8,SP
processNextCommand.exit:
        MOVEQ     #0,D0
        MOVE.B    D1,D0
        MOVE.L    -$C(A6),D2                    ; the saved D2
        UNLK      A6
        RTS
