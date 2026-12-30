; SNDDOIMMEDIATE.s
; _SndDoImmediate: sends a command to the modifiers and the synthesizer now, before all commands in
; the queue
; $00F94A-$00F9A8
;
; The start of CallPascal.s also tells about this file.
;
; FAULTS. SNDDOIMMEDIATE has a fault.

;---------------------------------------------------------------------------------------------------
; SNDDOIMMEDIATE                                                                            $00F94A
;
; _SndDoImmediate: sends a command to the modifiers and the synthesizer now, before all commands in
; the queue. It does this also if the channel waits.
;
; There is a fault: the timer interrupt stays on. It can send an ampCmd or a timbreCmd from the
; queue while the note synthesizer makes the wave for this command. The wave then has parts of the
; 2 commands, and the sound is incorrect until the next such command.
;
; In:    4(SP).L  address of the command
;        8(SP).L  channel
; Out:   $C(SP).W 0 or badChannel
; Uses:  D0-D2, A0, A1 and what a synthesizer or a modifier changes
; Doc:   Inside Macintosh V, The Sound Manager, Sound Manager Routines
;---------------------------------------------------------------------------------------------------
SNDDOIMMEDIATE:
        LINK.W    A6,#-8
        MOVEM.L   A3-A4,-(SP)
        MOVEA.L   8(A6),A4                      ; address of the command
        MOVEA.L   $C(A6),A3                     ; channel
        MOVE.L    A3,-(SP)
        JSR       checkChannel(PC)
        TST.B     D0
        ADDQ.L    #4,SP
        BEQ.S     SNDDOIMMEDIATE.good
        MOVE.W    #badChannel,$10(A6)
        BRA.S     SNDDOIMMEDIATE.exit
SNDDOIMMEDIATE.good:
        LEA       diCmd(A6),A0                  ; processCommand changes the command, thus it gets a copy
        MOVEA.L   A4,A1
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (A1)+,(A0)+
        PEA       diCmd(A6)
        MOVE.L    A3,-(SP)
        JSR       processCommand(PC)
        CLR.W     $10(A6)                       ; no error
        ADDQ.L    #8,SP
SNDDOIMMEDIATE.exit:
        MOVEM.L   -$10(A6),A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDQ.W    #8,SP                         ; remove the arguments
        JMP       (A0)
        DC.B      $8E,'SNDDOIMMEDIATE',0        ; the name of the routine, for a debugger
        DC.W      0                             ; no constants follow the name
