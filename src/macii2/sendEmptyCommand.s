; sendEmptyCommand.s
; Tells the synthesizer with an emptyCmd that the queue of the channel is empty
; $005452-$005484
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; sendEmptyCommand                                                                          $005452
;
; Tells the synthesizer with an emptyCmd that the queue of the channel is empty. It does this one
; time after each last command.
;
; In:    4(SP).L  channel
; Out:   none
; Uses:  D0, D1, A0, A1
;---------------------------------------------------------------------------------------------------
sendEmptyCommand:
        LINK.W    A6,#-8
        MOVE.L    A2,-(SP)
        MOVEA.L   8(A6),A2
        BTST      #4,sndFlags+1(A2)             ; bit of sfEmpty
        BEQ.S     sendEmptyCommand.done         ; no emptyCmd is due
        MOVE.W    #emptyCmd,pnCmd(A6)           ; the parameters of the command are not set
        PEA       pnCmd(A6)
        MOVE.L    A2,-(SP)
        JSR       processCommand(PC)
        ANDI.W    #~sfEmpty,sndFlags(A2)
        ADDQ.L    #8,SP
sendEmptyCommand.done:
        MOVEA.L   -$C(A6),A2                    ; the saved A2
        UNLK      A6
        RTS
