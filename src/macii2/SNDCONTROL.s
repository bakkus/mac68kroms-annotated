; SNDCONTROL.s
; The trap _SndControl: sends a command to a 'snth' resource without a channel
; $005C00-$005CAC
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SNDCONTROL                                                                                $005C00
;
; _SndControl: sends a command to a 'snth' resource without a channel, for example an availableCmd.
; The answer is in the command.
;
; In:    4(SP).L  address of the command
;        8(SP).W  ID of the 'snth' resource
; Out:   the command, changed by the synthesizer or modifier
;        $A(SP).W 0, resProblem, or the error of the Resource Manager
; Uses:  D0, D1, A0, A1 and what a synthesizer or a modifier changes
; Doc:   Inside Macintosh V, The Sound Manager, Sound Manager Routines
;---------------------------------------------------------------------------------------------------
SNDCONTROL:
        MOVEM.L   D3-D5/A2,-(SP)
        MOVE.W    $18(SP),D3                    ; ID of the resource
        MOVE.L    $14(SP),D4                    ; address of the command
        TST.W     D3
        BEQ.W     SNDCONTROL.channel            ; ID 0
        ; Load the 'snth' resource with ResLoad = TRUE, as in SNDADDMODIFIER.
        MOVEQ     #0,D5
        MOVE.B    ResLoad,D5
        MOVE.B    #1,-(SP)
        _SetResLoad
        SUBQ.L    #4,SP
        MOVE.L    #synthCodeRsrc,-(SP)
        MOVE.W    D3,-(SP)
        _RGetResource
        MOVE.L    (SP)+,D0
        MOVEA.L   D0,A2
        CMPA.W    #0,A2
        BEQ.W     SNDCONTROL.resError
        TST.L     (A2)
        BNE.S     SNDCONTROL.loaded             ; the resource is in memory
SNDCONTROL.resError:
        SUBQ.L    #2,SP
        _ResError
        MOVE.W    (SP)+,D0
        MOVE.W    D0,D3
        BEQ.S     SNDCONTROL.noError
        MOVE.W    D3,D0
        EXT.L     D0
        BRA.S     SNDCONTROL.restore
SNDCONTROL.noError:
        MOVE.L    #resProblem,D0
SNDCONTROL.restore:
        MOVE.W    D0,D3                         ; keep the error during _SetResLoad
        MOVE.B    D5,-(SP)
        _SetResLoad
        BRA.S     SNDCONTROL.exit
SNDCONTROL.loaded:
        MOVE.B    D5,-(SP)
        _SetResLoad
        MOVE.L    A2,-(SP)
        JSR       HGetState(PC)
        MOVE.B    D0,D3                         ; the old state of the handle
        MOVE.L    A2,-(SP)
        JSR       HLock(PC)
        MOVE.L    (A2),D0
        SUBQ.L    #2,SP                         ; the result, a Boolean
        CLR.L     -(SP)                         ; chan = NIL
        MOVE.L    D4,-(SP)
        CLR.L     -(SP)                         ; mod = NIL
        MOVE.L    D0,-(SP)
        JSR       CallPascal(PC)
        MOVEQ     #0,D0
        MOVE.B    (SP)+,D0                      ; the result has no effect
        MOVE.B    D3,D0
        EXT.W     D0
        EXT.L     D0
        MOVE.L    D0,-(SP)
        MOVE.L    A2,-(SP)
        JSR       HSetState(PC)
        LEA       $10(SP),SP
        BRA.S     SNDCONTROL.ok
        ; With the ID 0, ChannelModifier gets the channel NIL. A quietCmd then writes to address
        ; $1C, and other commands of a channel also use low memory.
SNDCONTROL.channel:
        MOVE.L    D4,-(SP)
        CLR.L     -(SP)
        JSR       ChannelModifier(PC)
        ADDQ.L    #8,SP
SNDCONTROL.ok:
        CLR.W     D3
SNDCONTROL.exit:
        MOVE.W    D3,$1A(SP)
        MOVEM.L   (SP)+,D3-D5/A2
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDQ.L    #6,SP                         ; remove the arguments
        JMP       (A0)
