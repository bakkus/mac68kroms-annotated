; sendEmptyCommand.s
; Tells the synthesizer with an emptyCmd that the queue of the channel is empty
; $00F466-$00F4AC
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; sendEmptyCommand                                                                          $00F466
;
; Tells the synthesizer with an emptyCmd that the queue of the channel is empty. It does this one
; time after each last command.
;
; In:    4(SP).L  channel
; Out:   none
; Uses:  D0-D2, A0, A1 and what a synthesizer or a modifier changes
;---------------------------------------------------------------------------------------------------
sendEmptyCommand:
        LINK.W    A6,#-8
        MOVE.L    A3,-(SP)
        MOVEA.L   8(A6),A3
        MOVEQ     #sfEmpty,D0
        AND.W     sndFlags(A3),D0
        BEQ.S     sendEmptyCommand.done         ; no emptyCmd waits
        MOVE.W    #emptyCmd,pnCmd(A6)           ; the parameters of the command are not set
        PEA       pnCmd(A6)
        MOVE.L    A3,-(SP)
        JSR       processCommand(PC)
        ANDI.W    #~sfEmpty,sndFlags(A3)
        ADDQ.L    #8,SP
sendEmptyCommand.done:
        MOVEA.L   -$C(A6),A3
        UNLK      A6
        RTS
        DC.B      $90,'sendEmptyCommand',0      ; the name of the routine, for a debugger
        DC.W      0                             ; no constants follow the name
