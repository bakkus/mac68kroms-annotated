; processCommandFrom.s
; Sends a command through a list of modifiers, and at the end to ChannelModifier
; $00F35C-$00F3D8
;
; The start of CallPascal.s also tells about this file.
;
; FAULTS. processCommandFrom has a fault.

;---------------------------------------------------------------------------------------------------
; processCommandFrom                                                                        $00F35C
;
; Sends a command through a list of modifiers, and at the end to ChannelModifier. The last modifier
; in the list is the synthesizer. The routine calls itself for each next stub. If a modifier gives
; TRUE, it wants to send one more command, and gets a requestNextCmd to put that command into.
;
; In:    4(SP).L  channel
;        8(SP).L  command, 8 bytes
;        $C(SP).L the first modifier stub, 0 = only ChannelModifier
; Out:   the command is a requestNextCmd at the end. The command of the caller is lost
; Uses:  D0-D2, A0, A1 and what a synthesizer or a modifier changes
;---------------------------------------------------------------------------------------------------
processCommandFrom:
        LINK.W    A6,#0
        MOVEM.L   D6-D7/A3-A4,-(SP)
        MOVEA.L   $10(A6),A4                    ; modifier stub
        MOVEA.L   $C(A6),A3                     ; command
        CLR.W     D6                            ; how many times in sequence the modifier asked
        ; A nullCmd goes no further. If the first command is a nullCmd, D7 is not set, and .next
        ; tests a value of the caller. The caller can be this routine, after a modifier that makes a
        ; nullCmd and gives TRUE. The next stub then gets a requestNextCmd.
processCommandFrom.again:
        TST.W     (A3)
        BEQ.S     processCommandFrom.next
        MOVE.L    A4,D0
        BEQ.S     processCommandFrom.channel    ; no modifier
        SUBQ.L    #2,SP                         ; space for the result, a Boolean
        MOVE.L    8(A6),-(SP)
        MOVE.L    A3,-(SP)
        MOVE.L    A4,-(SP)
        MOVE.L    msCode(A4),-(SP)              ; MySynth (chan, comm, mod)
        JSR       CallPascal(PC)
        MOVE.B    (SP)+,D7                      ; TRUE: the modifier has one more command
        MOVE.L    (A4),-(SP)                    ; msNext: the changed command goes to the next stub
        MOVE.L    A3,-(SP)
        MOVE.L    8(A6),-(SP)
        JSR       processCommandFrom(PC)
        LEA       $C(SP),SP
        BRA.S     processCommandFrom.next
processCommandFrom.channel:
        CLR.B     D7                            ; no more commands from here
        MOVE.L    A3,-(SP)
        MOVE.L    8(A6),-(SP)
        JSR       ChannelModifier(PC)
        ADDQ.L    #8,SP
processCommandFrom.next:
        MOVE.W    #requestNextCmd,(A3)
        ADDQ.W    #1,D6
        MOVE.W    D6,param1(A3)                 ; the number of the request
        TST.B     D7
        BNE.S     processCommandFrom.again      ; ask the modifier again
        MOVEM.L   -$10(A6),D6-D7/A3-A4
        UNLK      A6
        RTS
        DC.B      $92,'processCommandFrom',0    ; the name of the routine, for a debugger
        DC.W      0                             ; no constants follow the name
