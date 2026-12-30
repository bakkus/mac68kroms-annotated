; SNDDISPOSECHANNEL.s
; _SndDisposeChannel: sends a quietCmd to a channel, waits until it went through all modifiers, and
; then releases the channel
; $00FC32-$00FCD2
;
; The start of CallPascal.s also tells about this file.
;
; FAULTS. SNDDISPOSECHANNEL has a fault.

;---------------------------------------------------------------------------------------------------
; SNDDISPOSECHANNEL                                                                         $00FC32
;
; _SndDisposeChannel: sends a quietCmd to a channel, waits until it went through all modifiers, and
; then releases the channel. The wait has no end if a modifier takes the quietCmd away, or if the
; channel does not read its queue.
;
; In:    4(SP).B  quietNow: TRUE = remove all commands from the queue first
;        6(SP).L  channel
; Out:   $A(SP).W 0 or badChannel
; Uses:  D0-D2, A0, A1 and what a synthesizer or a modifier changes
; Doc:   Inside Macintosh V, The Sound Manager, Sound Manager Routines
;---------------------------------------------------------------------------------------------------
SNDDISPOSECHANNEL:
        LINK.W    A6,#-8
        MOVE.L    A3,-(SP)
        MOVEA.L   $A(A6),A3                     ; channel
        MOVE.L    A3,-(SP)
        JSR       checkChannel(PC)
        TST.B     D0
        ADDQ.L    #4,SP
        BEQ.S     SNDDISPOSECHANNEL.good
        MOVE.W    #badChannel,$E(A6)
        BRA.S     SNDDISPOSECHANNEL.exit
        ; Only a new quietCmd clears sfQuiet. If ChannelModifier had a quietCmd, the channel goes
        ; away at once, with all the commands in its queue.
SNDDISPOSECHANNEL.good:
        MOVEQ     #sfQuiet,D0
        AND.W     sndFlags(A3),D0
        BNE.S     SNDDISPOSECHANNEL.release
        TST.B     8(A6)                         ; quietNow
        BEQ.S     SNDDISPOSECHANNEL.queued      ; let the queue come to its end
        MOVE.W    #flushCmd,dsCmd(A6)           ; the parameters are not set
        SUBQ.L    #2,SP
        MOVE.L    A3,-(SP)
        PEA       dsCmd(A6)
        _SndDoImmediate
        MOVE.W    #quietCmd,dsCmd(A6)
        SUBQ.L    #2,SP
        MOVE.L    A3,-(SP)
        PEA       dsCmd(A6)
        _SndDoImmediate
        ADDQ.L    #4,SP                         ; the 2 results
        BRA.S     SNDDISPOSECHANNEL.waitQuiet
SNDDISPOSECHANNEL.queued:
        MOVE.W    #quietCmd,dsCmd(A6)
        SUBQ.L    #2,SP
        MOVE.L    A3,-(SP)
        PEA       dsCmd(A6)
        MOVEQ     #0,D0
        MOVE.B    D0,-(SP)                      ; noWait = FALSE
        _SndDoCommand
        ADDQ.L    #2,SP                         ; the result
SNDDISPOSECHANNEL.waitQuiet:
        MOVEQ     #sfQuiet,D0                   ; the mask
        MOVE.L    D0,-(SP)
        PEA       sndFlags(A3)
        JSR       WaitBit(PC)                   ; until ChannelModifier gets the quietCmd
        ADDQ.L    #8,SP
SNDDISPOSECHANNEL.release:
        MOVE.L    A3,-(SP)
        JSR       disposChannel(PC)
        CLR.W     $E(A6)
        ADDQ.L    #4,SP
SNDDISPOSECHANNEL.exit:
        MOVEA.L   -$C(A6),A3
        UNLK      A6
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDQ.W    #6,SP                         ; remove the arguments
        JMP       (A0)
        DC.B      $91,'SNDDISPOSECHANNEL'       ; the name of the routine, for a debugger
        DC.W      0                             ; no constants follow the name
