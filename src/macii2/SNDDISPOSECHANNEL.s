; SNDDISPOSECHANNEL.s
; _SndDisposeChannel: sends a quietCmd to a channel, waits until it went through all modifiers, and
; then releases the channel
; $005A5E-$005AEE
;
; The start of CallPascal.s also tells about this file.
;
; FAULTS. SNDDISPOSECHANNEL has a fault.

;---------------------------------------------------------------------------------------------------
; SNDDISPOSECHANNEL                                                                         $005A5E
;
; _SndDisposeChannel: sends a quietCmd to a channel, waits until it went through all modifiers, and
; then releases the channel. The wait has no end if a modifier takes the quietCmd away, or if the
; channel does not read its queue.
;
; In:    4(SP).B  quietNow: TRUE = remove all commands from the queue first
;        6(SP).L  channel
; Out:   $A(SP).W 0 or badChannel
; Uses:  D0-D2, A0, A1
; Doc:   Inside Macintosh V, The Sound Manager, Sound Manager Routines
;---------------------------------------------------------------------------------------------------
SNDDISPOSECHANNEL:
        LINK.W    A6,#-8
        MOVE.L    A2,-(SP)
        MOVEA.L   $A(A6),A2                     ; channel
        MOVE.B    8(A6),D2                      ; quietNow
        MOVE.L    A2,-(SP)
        JSR       checkChannel(PC)
        MOVE.B    D0,D0                         ; test the result, a byte
        ADDQ.L    #4,SP
        BEQ.S     SNDDISPOSECHANNEL.good
        MOVE.W    #badChannel,D0
        BRA.S     SNDDISPOSECHANNEL.exit
        ; Only a new quietCmd clears sfQuiet. If ChannelModifier had a quietCmd, the channel
        ; goes away at once, with all the commands in its queue.
SNDDISPOSECHANNEL.good:
        BTST      #1,sndFlags+1(A2)             ; bit of sfQuiet
        BNE.S     SNDDISPOSECHANNEL.release
        TST.B     D2
        BEQ.S     SNDDISPOSECHANNEL.queued      ; let the queue come to its end
        MOVE.W    #flushCmd,dsCmd(A6)           ; the parameters are not set
        SUBQ.L    #2,SP
        MOVE.L    A2,-(SP)
        PEA       dsCmd(A6)
        _SndDoImmediate
        MOVE.W    (SP)+,D0
        EXT.L     D0
        MOVE.W    #quietCmd,dsCmd(A6)
        SUBQ.L    #2,SP
        MOVE.L    A2,-(SP)
        PEA       dsCmd(A6)
        _SndDoImmediate
        BRA.S     SNDDISPOSECHANNEL.waitQuiet
SNDDISPOSECHANNEL.queued:
        MOVE.W    #quietCmd,dsCmd(A6)
        SUBQ.L    #2,SP
        MOVE.L    A2,-(SP)
        PEA       dsCmd(A6)
        CLR.B     -(SP)                         ; noWait = FALSE
        _SndDoCommand
SNDDISPOSECHANNEL.waitQuiet:
        MOVE.W    (SP)+,D0
        EXT.L     D0
        PEA       sfQuiet                       ; the mask
        PEA       sndFlags(A2)
        JSR       WaitBit(PC)                   ; until ChannelModifier gets the quietCmd
        ADDQ.L    #8,SP
SNDDISPOSECHANNEL.release:
        MOVE.L    A2,-(SP)
        JSR       disposChannel(PC)
        CLR.W     D0
        ADDQ.L    #4,SP
SNDDISPOSECHANNEL.exit:
        MOVE.W    D0,$E(A6)
        MOVEA.L   -$C(A6),A2
        UNLK      A6
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDQ.L    #6,SP                         ; remove the arguments
        JMP       (A0)
