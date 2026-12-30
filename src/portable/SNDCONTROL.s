; SNDCONTROL.s
; _SndControl: sends a command to a 'snth' resource without a channel, for example an availableCmd
; $00FF0C-$00FFEA
;
; The start of CallPascal.s also tells about this file.
;
; FAULTS. SNDCONTROL has a fault.

;---------------------------------------------------------------------------------------------------
; SNDCONTROL                                                                                $00FF0C
;
; _SndControl: sends a command to a 'snth' resource without a channel, for example an availableCmd.
; The answer is in the command. The routine tries the resource with the ID +
; $800 first, and then the resource with the ID. It also does this for an ID of $800 or more.
;
; In:    4(SP).L  address of the command
;        8(SP).W  ID of the 'snth' resource
; Out:   the command, changed by the synthesizer or modifier
;        $A(SP).W 0, or resProblem for each error of the Resource Manager
; Uses:  D0-D2, A0, A1 and what a synthesizer or a modifier changes
; Doc:   Inside Macintosh V, The Sound Manager, Sound Manager Routines
;---------------------------------------------------------------------------------------------------
SNDCONTROL:
        LINK.W    A6,#-4
        MOVEM.L   D4-D7/A3-A4,-(SP)
        MOVEA.L   8(A6),A4                      ; address of the command
        MOVE.W    $C(A6),D6                     ; ID of the resource
        BEQ.W     SNDCONTROL.channel            ; ID 0
        ; Load the 'snth' resource with ResLoad = TRUE, as in SNDADDMODIFIER. But here an ID of $800
        ; or more also gets the second try.
        MOVE.W    D6,D5
        ADDI.W    #$800,D5
        MOVEQ     #0,D0
        MOVE.B    ResLoad,D0
        MOVE.W    D0,D4                         ; D4 = the old ResLoad
        MOVEQ     #1,D0
        MOVE.B    D0,-(SP)
        _SetResLoad
        SUBQ.L    #4,SP
        MOVE.L    #synthCodeRsrc,-(SP)
        MOVE.W    D5,-(SP)
        JSR       MYGETRESOURCE(PC)
        MOVEA.L   (SP)+,A3
        MOVE.L    A3,D0
        BEQ.S     SNDCONTROL.tryLow
        TST.L     (A3)
        BNE.S     SNDCONTROL.loaded
SNDCONTROL.tryLow:
        SUBQ.L    #4,SP
        MOVE.L    #synthCodeRsrc,-(SP)
        MOVE.W    D6,-(SP)
        JSR       MYGETRESOURCE(PC)
        MOVEA.L   (SP)+,A3
        MOVE.L    A3,D0
        BEQ.S     SNDCONTROL.resError
        TST.L     (A3)
        BNE.S     SNDCONTROL.loaded             ; the resource is in memory
SNDCONTROL.resError:
        SUBQ.L    #2,SP
        _ResError
        MOVE.W    (SP)+,D7
        BEQ.S     SNDCONTROL.noError
        EXT.L     D7
        MOVE.L    D7,D0
        BRA.S     SNDCONTROL.restore
SNDCONTROL.noError:
        MOVE.L    #resProblem,D0
SNDCONTROL.restore:
        MOVE.W    D0,D7                         ; keep the error during _SetResLoad
        MOVE.B    D4,-(SP)
        _SetResLoad
        MOVE.W    D7,$E(A6)
        BRA.S     SNDCONTROL.exit
SNDCONTROL.loaded:
        MOVE.B    D4,-(SP)
        _SetResLoad
        MOVE.L    A3,-(SP)
        JSR       HGetState(PC)
        MOVE.B    D0,D4                         ; the old state of the handle
        MOVE.L    A3,-(SP)
        JSR       HLock(PC)
        MOVE.L    (A3),scCode(A6)
        SUBQ.L    #2,SP                         ; the result, a Boolean, without effect
        MOVEQ     #0,D0
        MOVE.L    D0,-(SP)                      ; chan = NIL
        MOVE.L    A4,-(SP)
        MOVE.L    D0,-(SP)                      ; mod = NIL
        MOVE.L    scCode(A6),-(SP)
        JSR       CallPascal(PC)
        EXT.W     D4
        EXT.L     D4
        MOVE.L    D4,-(SP)
        MOVE.L    A3,-(SP)
        JSR       HSetState(PC)
        LEA       $12(SP),SP
        BRA.S     SNDCONTROL.ok
        ; With the ID 0, ChannelModifier gets the channel NIL. A quietCmd then writes to address
        ; $1C, and other commands of a channel also use low memory.
SNDCONTROL.channel:
        MOVE.L    A4,-(SP)
        MOVEQ     #0,D0
        MOVE.L    D0,-(SP)
        JSR       ChannelModifier(PC)
        ADDQ.L    #8,SP
SNDCONTROL.ok:
        CLR.W     $E(A6)
SNDCONTROL.exit:
        MOVEM.L   -$1C(A6),D4-D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDQ.W    #6,SP                         ; remove the arguments
        JMP       (A0)
        DC.B      $8A,'SNDCONTROL',0            ; the name of the routine, for a debugger
        DC.W      0                             ; no constants follow the name
