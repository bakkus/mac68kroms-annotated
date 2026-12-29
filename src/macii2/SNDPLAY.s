; SNDPLAY.s
; _SndPlay: plays an 'snd ' resource
; $005AEE-$005C00
;
; The start of CallPascal.s also tells about this file.
;
; FAULTS. SNDPLAY has a fault.

;---------------------------------------------------------------------------------------------------
; SNDPLAY                                                                                   $005AEE
;
; _SndPlay: plays an 'snd ' resource. If the program gives no channel, the routine makes one, and
; waits until the sound is at its end. With a channel of the program, the routine puts the commands
; into the queue and does not wait for the end, because it ignores the parameter async.
;
; In:    4(SP).B  async, not used
;        6(SP).L  handle of the resource
;        $A(SP).L channel, or NIL
; Out:   $E(SP).W 0, resProblem, badFormat, badChannel, or the error of another call
; Uses:  D0-D2, A0, A1
; Doc:   Inside Macintosh V, The Sound Manager, page V-477, and Sound Resources, page V-490
;---------------------------------------------------------------------------------------------------
SNDPLAY:
        LINK.W    A6,#-4
        MOVEM.L   D3-D4/A2,-(SP)
        MOVE.L    $E(A6),D2                     ; channel
        MOVEA.L   $A(A6),A2
        MOVE.B    8(A6),D0                      ; async: the next instruction writes over it
        MOVE.L    A2,D0
        BEQ.W     SNDPLAY.noResource            ; NIL
        TST.L     (A2)
        BNE.S     SNDPLAY.loaded
SNDPLAY.noResource:
        MOVE.W    #resProblem,D2                ; the handle is empty
        BRA.W     SNDPLAY.exit
        ; Only format 1 is good here. The resources of format 2 give an error.
SNDPLAY.loaded:
        MOVEA.L   (A2),A0
        CMPI.W    #1,(A0)
        BEQ.S     SNDPLAY.format
        MOVE.W    #badFormat,D2
        BRA.W     SNDPLAY.exit
SNDPLAY.format:
        TST.L     D2
        SEQ       D3                            ; D3 = 1: this routine makes the channel
        NEG.B     D3
        BEQ.S     SNDPLAY.given                 ; the program gave a channel
        CLR.L     plChan(A6)
        SUBQ.L    #2,SP                         ; the result
        PEA       plChan(A6)
        CLR.W     -(SP)                         ; without a synthesizer
        CLR.L     -(SP)
        CLR.L     -(SP)
        _SndNewChannel
        MOVE.W    (SP)+,D0
        MOVE.W    D0,D2
        BEQ.S     SNDPLAY.synth
        BRA.W     SNDPLAY.exit
SNDPLAY.given:
        MOVE.L    D2,-(SP)
        JSR       checkChannel(PC)
        MOVE.B    D0,D0                         ; test the result, a byte
        ADDQ.L    #4,SP
        BEQ.S     SNDPLAY.keep
        MOVE.W    #badChannel,D2
        BRA.W     SNDPLAY.exit
SNDPLAY.keep:
        MOVE.L    D2,plChan(A6)
SNDPLAY.synth:
        MOVEA.L   (A2),A0
        TST.W     2(A0)
        BNE.S     SNDPLAY.play                  ; the resource names its synthesizer or modifiers
        MOVEA.L   plChan(A6),A0
        TST.L     firstMod(A0)
        BNE.S     SNDPLAY.play                  ; the channel has a synthesizer
        ; A sound without a synthesizer gets the 'snth' resource 2. In Inside Macintosh V, this must
        ; be the note synthesizer, with the ID 1. The Portable has 1 here. System 4.2 has no 'snth'
        ; 2.
        SUBQ.L    #2,SP
        MOVE.L    plChan(A6),-(SP)
        CLR.L     -(SP)
        MOVE.W    #2,-(SP)
        CLR.L     -(SP)
        _SndAddModifier
        MOVE.W    (SP)+,D0
        MOVE.W    D0,D2
        BEQ.S     SNDPLAY.play
        TST.B     D3
        BEQ.S     SNDPLAY.toExit                ; the program made the channel
        MOVE.L    plChan(A6),-(SP)
        JSR       disposChannel(PC)
        ADDQ.L    #4,SP
SNDPLAY.toExit:
        BRA.S     SNDPLAY.exit
SNDPLAY.play:
        MOVE.L    A2,-(SP)
        JSR       HGetState(PC)
        MOVE.B    D0,D4                         ; the old state of the handle
        MOVE.L    A2,-(SP)
        JSR       HLock(PC)
        MOVE.L    A2,-(SP)
        MOVE.L    plChan(A6),-(SP)
        JSR       pumpResource(PC)
        MOVE.W    D0,D2
        LEA       $10(SP),SP
        BEQ.S     SNDPLAY.ok
        TST.B     D3
        BEQ.S     SNDPLAY.restore               ; the program made the channel
        MOVE.L    plChan(A6),-(SP)
        JSR       disposChannel(PC)
        ADDQ.L    #4,SP
        BRA.S     SNDPLAY.restore
SNDPLAY.ok:
        TST.B     D3
        BEQ.S     SNDPLAY.restore               ; do not wait for the sound
        SUBQ.L    #2,SP
        MOVE.L    plChan(A6),-(SP)
        CLR.B     -(SP)                         ; quietNow = FALSE: wait for the end of the sound
        _SndDisposeChannel
        MOVE.W    (SP)+,D0
        MOVE.W    D0,D2
        ; The queue of a channel of the program can still have commands with an address in the
        ; resource. After this the resource can move, unless the program locked it.
SNDPLAY.restore:
        MOVE.B    D4,D0
        EXT.W     D0
        EXT.L     D0
        MOVE.L    D0,-(SP)
        MOVE.L    A2,-(SP)
        JSR       HSetState(PC)
        ADDQ.L    #8,SP
SNDPLAY.exit:
        MOVE.W    D2,$12(A6)
        MOVEM.L   -$10(A6),D3-D4/A2
        UNLK      A6
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDA.L    #$A,SP                        ; remove the arguments
        JMP       (A0)
