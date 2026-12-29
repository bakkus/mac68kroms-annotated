; processCommandFrom.s
; Sends a command through a list of modifiers, and at the end to ChannelModifier
; $00538C-$0053F4
;
; The start of CallPascal.s also tells about this file.
;
; FAULTS. processCommandFrom has a fault.

;---------------------------------------------------------------------------------------------------
; processCommandFrom                                                                        $00538C
;
; Sends a command through a list of modifiers, and at the end to ChannelModifier. The last modifier
; in the list is the synthesizer. The routine calls itself for each next stub. If a modifier gives
; TRUE, it wants to send one more command, and gets a requestNextCmd to put that command into.
;
; In:    4(SP).L  channel
;        8(SP).L  command, 8 bytes
;        $C(SP).L the first modifier stub, 0 = only ChannelModifier
; Out:   the command is a requestNextCmd at the end. The command of the caller is lost
; Uses:  D0, D1, A0, A1 and what a synthesizer or a modifier changes
;---------------------------------------------------------------------------------------------------
processCommandFrom:
        MOVEM.L   D2-D6/A2-A3,-(SP)
        MOVE.L    $20(SP),D5                    ; channel
        MOVEA.L   $24(SP),A2                    ; command
        MOVEA.L   $28(SP),A3                    ; modifier stub
        CLR.W     D6                            ; how many times in sequence the modifier asked
        MOVEQ     #requestNextCmd,D4
        MOVEQ     #0,D3
        MOVE.L    A3,D0
        SNE       D3                            ; D3 = 1: there is a modifier
        NEG.B     D3
        ; A nullCmd goes no further. If the first command is a nullCmd, D2 is not set, and .next
        ; tests a value of the caller. The caller can be this routine, after a modifier that makes a
        ; nullCmd and gives TRUE. The next stub then gets a requestNextCmd.
processCommandFrom.again:
        TST.W     cmd(A2)
        BEQ.S     processCommandFrom.next
        TST.L     D3
        BEQ.S     processCommandFrom.channel
        SUBQ.L    #2,SP                         ; space for the result, a Boolean
        MOVE.L    D5,-(SP)
        MOVE.L    A2,-(SP)
        MOVE.L    A3,-(SP)
        MOVE.L    msCode(A3),-(SP)              ; MySynth (chan, comm, mod)
        JSR       CallPascal(PC)
        MOVE.B    (SP)+,D0
        MOVE.B    D0,D2                         ; TRUE: the modifier has one more command
        MOVE.L    msNext(A3),-(SP)              ; the changed command goes to the next stub
        MOVE.L    A2,-(SP)
        MOVE.L    D5,-(SP)
        JSR       processCommandFrom(PC)
        LEA       $C(SP),SP
        BRA.S     processCommandFrom.next
processCommandFrom.channel:
        CLR.B     D2                            ; no more commands from here
        MOVE.L    A2,-(SP)
        MOVE.L    D5,-(SP)
        JSR       ChannelModifier(PC)
        ADDQ.L    #8,SP
processCommandFrom.next:
        MOVE.W    D4,cmd(A2)
        ADDQ.W    #1,D6
        MOVE.W    D6,param1(A2)                 ; the number of the request
        TST.B     D2
        BNE.W     processCommandFrom.again      ; ask the modifier again
        MOVEM.L   (SP)+,D2-D6/A2-A3
        RTS
