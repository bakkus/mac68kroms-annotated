; processNextCommand.s
; Takes the next command from the queue of a channel and sends it
; $00F41C-$00F466
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; processNextCommand                                                                        $00F41C
;
; Takes the next command from the queue of a channel and sends it.
;
; In:    4(SP).L  channel
; Out:   D0.L  0, or 1 = the queue is empty
; Uses:  D0-D2, A0, A1 and what a synthesizer or a modifier changes
;---------------------------------------------------------------------------------------------------
processNextCommand:
        LINK.W    A6,#-8
        MOVE.L    A3,-(SP)
        MOVEA.L   8(A6),A3
        PEA       pnCmd(A6)
        MOVE.L    A3,-(SP)
        JSR       nextFromQueue(PC)
        TST.B     D0
        ADDQ.L    #8,SP
        BEQ.S     processNextCommand.send
        MOVEQ     #1,D0                         ; the queue is empty
        BRA.S     processNextCommand.exit
processNextCommand.send:
        PEA       pnCmd(A6)
        MOVE.L    A3,-(SP)
        JSR       processCommand(PC)
        MOVEQ     #0,D0
        ADDQ.L    #8,SP
processNextCommand.exit:
        MOVEA.L   -$C(A6),A3
        UNLK      A6
        RTS
        DC.B      $92,'processNextCommand',0    ; the name of the routine, for a debugger
        DC.W      0                             ; no constants follow the name
