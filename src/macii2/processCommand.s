; processCommand.s
; Sends a command to all modifiers, to the synthesizer and to ChannelModifier
; $0053F4-$00541A
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; processCommand                                                                            $0053F4
;
; Sends a command to all modifiers, to the synthesizer and to ChannelModifier.
;
; In:    4(SP).L  channel
;        8(SP).L  command, 8 bytes
; Out:   the command is a requestNextCmd at the end
; Uses:  D0, D1, A0, A1
;---------------------------------------------------------------------------------------------------
processCommand:
        MOVEA.L   4(SP),A0
        MOVEA.L   8(SP),A1
        CMPI.W    #quietCmd,cmd(A1)
        BNE.S     processCommand.send
        ANDI.W    #~sfQuiet,sndFlags(A0)        ; ChannelModifier sets the flag when the command comes to it
processCommand.send:
        MOVE.L    firstMod(A0),-(SP)
        MOVE.L    A1,-(SP)
        MOVE.L    A0,-(SP)
        JSR       processCommandFrom(PC)
        LEA       $C(SP),SP
        RTS
