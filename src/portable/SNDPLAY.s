; SNDPLAY.s
; _SndPlay: plays an 'snd ' resource of format 1 or 2
; $00FCD2-$00FF0C
;
; The start of CallPascal.s also tells about this file.
;
; FAULTS. SNDPLAY has faults.

;---------------------------------------------------------------------------------------------------
; SNDPLAY                                                                                   $00FCD2
;
; _SndPlay: plays an 'snd ' resource of format 1 or 2. If the program gives no channel, the routine
; makes one. The end of the call is not the same in all cases:
;
;     channel     async    what the routine does
;     NIL         FALSE    waits until the sound is at its end, and releases the channel
;     NIL         TRUE     format 1: the same. Format 2: returns, and ASYNCHCALLBACK gets the end
;     given       both     puts the commands into the queue and returns
;
; With async = FALSE, the resource gets its old lock state back before the return. This is also so
; for a given channel, which can still have the address of the sound in its queue. With async =
; TRUE, the resource is locked at the return, also after an error of pumpResource or of the
; bufferCmd. Only ASYNCHCALLBACK gives the old state back, for format 2 and a channel that this
; routine made.
;
; In:    4(SP).B  async
;        6(SP).L  handle of the resource
;        $A(SP).L channel, or NIL
; Out:   $E(SP).W 0, resProblem, badFormat, badChannel, or the error of another call
; Uses:  D0-D2, A0, A1 and what a synthesizer or a modifier changes
; Doc:   Inside Macintosh V, The Sound Manager, page V-477, and Sound Resources, page V-490
;---------------------------------------------------------------------------------------------------
SNDPLAY:
        LINK.W    A6,#-$C
        MOVEM.L   D4-D7/A3-A4,-(SP)
        MOVE.B    8(A6),D4                      ; async
        MOVEA.L   $E(A6),A4                     ; channel
        MOVEA.L   $A(A6),A3                     ; handle of the resource
        MOVE.L    A3,D0
        BEQ.S     SNDPLAY.noResource
        TST.L     (A3)
        BNE.S     SNDPLAY.loaded
SNDPLAY.noResource:
        MOVE.W    #resProblem,$12(A6)           ; NIL or an empty handle
        BRA.W     SNDPLAY.return
SNDPLAY.loaded:
        MOVEA.L   (A3),A0
        MOVEQ     #secondSoundFormat,D0
        CMP.W     (A0),D0
        BLT.S     SNDPLAY.badFormat             ; more than 2
        MOVEA.L   (A3),A0
        TST.W     (A0)
        BGT.S     SNDPLAY.format
SNDPLAY.badFormat:
        MOVE.W    #badFormat,$12(A6)
        BRA.W     SNDPLAY.return
SNDPLAY.format:
        MOVE.L    A3,-(SP)
        JSR       HGetState(PC)
        MOVE.B    D0,D6                         ; D6 = the old state of the handle
        MOVE.L    A3,-(SP)
        JSR       MoveHHi(PC)
        MOVE.L    A3,-(SP)
        JSR       HLock(PC)
        MOVE.L    A4,D0
        SEQ       D5                            ; D5 = 1: this routine makes the channel
        NEG.B     D5
        LEA       $C(SP),SP
        BEQ.S     SNDPLAY.given
        MOVEQ     #0,D0
        MOVE.L    D0,plChannel(A6)
        SUBQ.L    #2,SP
        PEA       plChannel(A6)
        MOVEQ     #0,D1
        MOVE.W    D1,-(SP)                      ; without a synthesizer
        MOVE.L    D0,-(SP)                      ; init
        PEA       ASYNCHCALLBACK(PC)            ; the call-back routine, for an asynchronous sound of format 2
        _SndNewChannel
        MOVE.W    (SP)+,D7
        BEQ.S     SNDPLAY.tryFormat
        EXT.W     D6
        EXT.L     D6
        MOVE.L    D6,-(SP)
        MOVE.L    A3,-(SP)
        JSR       HSetState(PC)
        MOVE.W    D7,$12(A6)
        ADDQ.L    #8,SP
        BRA.W     SNDPLAY.return
        ; The program gave a channel.
SNDPLAY.given:
        MOVE.L    A4,-(SP)
        JSR       checkChannel(PC)
        TST.B     D0
        ADDQ.L    #4,SP
        BEQ.S     SNDPLAY.keep
        EXT.W     D6
        EXT.L     D6
        MOVE.L    D6,-(SP)
        MOVE.L    A3,-(SP)
        JSR       HSetState(PC)
        MOVE.W    #badChannel,$12(A6)
        ADDQ.L    #8,SP
        BRA.W     SNDPLAY.return
SNDPLAY.keep:
        MOVE.L    A4,plChannel(A6)
SNDPLAY.tryFormat:
        MOVEA.L   (A3),A0
        MOVEQ     #firstSoundFormat,D0
        CMP.W     (A0),D0
        BNE.W     SNDPLAY.format2
        ; Format 1 has a list of modifiers and a list of commands.
        MOVEA.L   (A3),A0
        TST.W     2(A0)
        BNE.S     SNDPLAY.play                  ; the resource names its synthesizer or modifiers
        MOVEA.L   plChannel(A6),A0
        TST.L     firstMod(A0)
        BNE.S     SNDPLAY.play                  ; the channel has a synthesizer
        ; A sound without a synthesizer gets the note synthesizer, the 'snth' resource 1. The ROM of
        ; the Mac II asks for the ID 2 here, which is an error.
        SUBQ.L    #2,SP
        MOVE.L    plChannel(A6),-(SP)
        MOVEQ     #0,D0
        MOVE.L    D0,-(SP)
        MOVEQ     #1,D1                         ; ID 1
        MOVE.W    D1,-(SP)
        MOVE.L    D0,-(SP)
        _SndAddModifier
        MOVE.W    (SP)+,D7
        BEQ.S     SNDPLAY.play
        TST.B     D5
        BEQ.S     SNDPLAY.synthError            ; the program made the channel
        MOVE.L    plChannel(A6),-(SP)
        JSR       disposChannel(PC)
        ADDQ.L    #4,SP
SNDPLAY.synthError:
        EXT.W     D6
        EXT.L     D6
        MOVE.L    D6,-(SP)
        MOVE.L    A3,-(SP)
        JSR       HSetState(PC)
        MOVE.W    D7,$12(A6)
        ADDQ.L    #8,SP
        BRA.W     SNDPLAY.return
SNDPLAY.play:
        MOVE.L    A3,-(SP)
        MOVE.L    plChannel(A6),-(SP)
        JSR       pumpResource(PC)
        MOVE.W    D0,D7
        ADDQ.L    #8,SP
        BEQ.S     SNDPLAY.played
        TST.B     D5
        BEQ.W     SNDPLAY.exit                  ; the program made the channel
        MOVE.L    plChannel(A6),-(SP)
        JSR       disposChannel(PC)
        ADDQ.L    #4,SP
        BRA.W     SNDPLAY.exit
SNDPLAY.played:
        TST.B     D5
        BEQ.W     SNDPLAY.exit                  ; do not wait for the sound
        SUBQ.L    #2,SP
        MOVE.L    plChannel(A6),-(SP)
        MOVEQ     #0,D0
        MOVE.B    D0,-(SP)                      ; quietNow = FALSE: wait for the end of the sound, also if async is TRUE
        _SndDisposeChannel
        MOVE.W    (SP)+,D7
        BRA.W     SNDPLAY.exit
        ; Format 2 has a list of commands, and then a sampled sound. The routine does not read the
        ; commands. It adds the sampled sound synthesizer to the channel at each call, also if the
        ; channel has it. Then it sends one bufferCmd with the address of the sound.
SNDPLAY.format2:
        MOVEA.L   (A3),A0
        MOVEQ     #secondSoundFormat,D0
        CMP.W     (A0),D0
        BNE.W     SNDPLAY.exit
        SUBQ.L    #2,SP
        MOVE.L    plChannel(A6),-(SP)
        MOVEQ     #0,D0
        MOVE.L    D0,-(SP)
        MOVEQ     #sampledSynth,D1
        MOVE.W    D1,-(SP)
        MOVE.L    D0,-(SP)
        _SndAddModifier
        MOVE.W    (SP)+,D7
        BEQ.S     SNDPLAY.playBuffer
        TST.B     D5
        BEQ.S     SNDPLAY.bufferError           ; the program made the channel
        MOVE.L    plChannel(A6),-(SP)
        JSR       disposChannel(PC)
        ADDQ.L    #4,SP
SNDPLAY.bufferError:
        EXT.W     D6
        EXT.L     D6
        MOVE.L    D6,-(SP)
        MOVE.L    A3,-(SP)
        JSR       HSetState(PC)
        MOVE.W    D7,$12(A6)
        ADDQ.L    #8,SP
        BRA.W     SNDPLAY.return
SNDPLAY.playBuffer:
        MOVE.W    #bufferCmd,plCmd(A6)
        CLR.W     plCmd+param1(A6)
        MOVEA.L   (A3),A4
        ADDQ.L    #4,A4                         ; A4 = the number of commands, at 4 of the resource
        MOVE.L    A4,D0
        ADDQ.L    #2,D0
        MOVE.W    (A4),D1
        EXT.L     D1
        ASL.L     #3,D1                         ; 8 bytes for each command
        ADD.L     D0,D1                         ; D1 = the address after the last command
        MOVE.L    D1,plCmd+param2(A6)
        SUBQ.L    #2,SP
        MOVE.L    plChannel(A6),-(SP)
        PEA       plCmd(A6)
        MOVEQ     #0,D0
        MOVE.B    D0,-(SP)                      ; noWait = FALSE
        _SndDoCommand
        MOVE.W    (SP)+,D7
        BEQ.S     SNDPLAY.buffered
        TST.B     D5
        BEQ.S     SNDPLAY.exit                  ; the program made the channel
        MOVE.L    plChannel(A6),-(SP)
        JSR       disposChannel(PC)
        ADDQ.L    #4,SP
        BRA.S     SNDPLAY.exit
SNDPLAY.buffered:
        TST.B     D4
        BEQ.S     SNDPLAY.synchronous
        ; Asynchronous: a callBackCmd after the sound tells ASYNCHCALLBACK the handle and its state.
        ; If the program gave the channel, its own call-back routine gets the command.
        MOVE.W    #callBackCmd,plCmd(A6)
        EXT.W     D6
        MOVE.W    D6,plCmd+param1(A6)
        MOVE.L    A3,plCmd+param2(A6)
        SUBQ.L    #2,SP
        MOVE.L    plChannel(A6),-(SP)
        PEA       plCmd(A6)
        MOVEQ     #0,D0
        MOVE.B    D0,-(SP)
        _SndDoCommand
        MOVE.W    (SP)+,D7
        BRA.S     SNDPLAY.exit
SNDPLAY.synchronous:
        TST.B     D5
        BEQ.S     SNDPLAY.exit                  ; do not wait for the sound
        SUBQ.L    #2,SP
        MOVE.L    plChannel(A6),-(SP)
        MOVEQ     #0,D0
        MOVE.B    D0,-(SP)                      ; quietNow = FALSE: wait for the end of the sound
        _SndDisposeChannel
        MOVE.W    (SP)+,D7
        ; With async = TRUE the resource stays locked here, also after an error or for format 1.
SNDPLAY.exit:
        TST.B     D4
        BNE.S     SNDPLAY.result
        EXT.W     D6
        EXT.L     D6
        MOVE.L    D6,-(SP)
        MOVE.L    A3,-(SP)
        JSR       HSetState(PC)                 ; the state from before the lock
        ADDQ.L    #8,SP
SNDPLAY.result:
        MOVE.W    D7,$12(A6)
SNDPLAY.return:
        MOVEM.L   -$24(A6),D4-D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDA.W    #$A,SP                        ; remove the arguments
        JMP       (A0)
        DC.B      $87,'SNDPLAY'                 ; the name of the routine, for a debugger
        DC.W      0                             ; no constants follow the name
