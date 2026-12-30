; processCommand.s
; Sends a command to all modifiers, to the synthesizer and to ChannelModifier
; $00F3D8-$00F41C
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; processCommand                                                                            $00F3D8
;
; Sends a command to all modifiers, to the synthesizer and to ChannelModifier.
;
; In:    4(SP).L  channel
;        8(SP).L  command, 8 bytes
; Out:   the command is a requestNextCmd at the end
; Uses:  D0-D2, A0, A1 and what a synthesizer or a modifier changes
;---------------------------------------------------------------------------------------------------
processCommand:
        LINK.W    A6,#0
        MOVEM.L   A3-A4,-(SP)
        MOVEA.L   $C(A6),A4                     ; command
        MOVEA.L   8(A6),A3                      ; channel
        MOVEQ     #quietCmd,D0
        CMP.W     (A4),D0
        BNE.S     processCommand.send
        ANDI.W    #~sfQuiet,sndFlags(A3)        ; ChannelModifier sets the flag when the command comes to it
processCommand.send:
        MOVE.L    firstMod(A3),-(SP)
        MOVE.L    A4,-(SP)
        MOVE.L    A3,-(SP)
        JSR       processCommandFrom(PC)
        MOVEM.L   -8(A6),A3-A4
        UNLK      A6
        RTS
        DC.B      $8E,'processCommand',0        ; the name of the routine, for a debugger
        DC.W      0                             ; no constants follow the name
