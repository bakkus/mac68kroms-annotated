; SNDDOIMMEDIATE.s
; _SndDoImmediate: sends a command to the modifiers and the synthesizer now, before all commands in
; the queue
; $005808-$005850
;
; The start of CallPascal.s also tells about this file.
;
; FAULTS. SNDDOIMMEDIATE has a fault.

;---------------------------------------------------------------------------------------------------
; SNDDOIMMEDIATE                                                                            $005808
;
; _SndDoImmediate: sends a command to the modifiers and the synthesizer now, before all commands in
; the queue. It does this also if the channel waits.
;
; There is a fault: the timer interrupt stays on. It can send an ampCmd or a timbreCmd from the
; queue while the note synthesizer makes the wave for this command. The wave then has parts of the 2
; commands, and the sound is incorrect until the next such command. The note synthesizer of System
; 4.2 makes a wave for an ampCmd only if chipVersion is 0.
;
; In:    4(SP).L  address of the command
;        8(SP).L  channel
; Out:   $C(SP).W 0 or badChannel
; Uses:  D0-D2, A0, A1
; Doc:   Inside Macintosh V, The Sound Manager, Sound Manager Routines
;---------------------------------------------------------------------------------------------------
SNDDOIMMEDIATE:
        LINK.W    A6,#-8
        MOVE.L    A2,-(SP)
        MOVE.L    $C(A6),D2                     ; channel
        MOVEA.L   8(A6),A2                      ; address of the command
        MOVE.L    D2,-(SP)
        JSR       checkChannel(PC)
        MOVE.B    D0,D0                         ; test the result, a byte
        ADDQ.L    #4,SP
        BEQ.S     SNDDOIMMEDIATE.good
        MOVE.W    #badChannel,D0
        BRA.S     SNDDOIMMEDIATE.exit
SNDDOIMMEDIATE.good:
        MOVEA.L   A2,A0                         ; processCommand changes the command, thus it gets a copy
        LEA       diCmd(A6),A1
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        PEA       diCmd(A6)
        MOVE.L    D2,-(SP)
        JSR       processCommand(PC)
        CLR.W     D0
        ADDQ.L    #8,SP
SNDDOIMMEDIATE.exit:
        MOVE.W    D0,$10(A6)
        MOVEA.L   -$C(A6),A2
        UNLK      A6
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDQ.L    #8,SP                         ; remove the arguments
        JMP       (A0)
