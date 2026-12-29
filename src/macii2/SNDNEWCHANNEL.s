; SNDNEWCHANNEL.s
; _SndNewChannel: prepares a channel and puts it at the start of the list
; $005984-$005A5E
;
; The start of CallPascal.s also tells about this file.
;
; FAULTS. SNDNEWCHANNEL has a fault.

;---------------------------------------------------------------------------------------------------
; SNDNEWCHANNEL                                                                             $005984
;
; _SndNewChannel: prepares a channel and puts it at the start of the list. If the program gives no
; record, the routine makes one in the current heap. The first call after the start of the system
; also makes the globals of the Sound Manager.
;
; In:    4(SP).L  the call-back routine, or NIL
;        8(SP).L  init, for the synthesizer
;        $C(SP).W ID of the 'snth' resource of the synthesizer, 0 = none
;        $E(SP).L address of a variable: the address of a record of the program, or NIL
; Out:   the variable has the channel
;        $12(SP).W 0, badChannel, or the error of _SndAddModifier or the Memory Manager
; Uses:  D0-D2, A0, A1
; Doc:   Inside Macintosh V, The Sound Manager, Sound Manager Routines
;---------------------------------------------------------------------------------------------------
SNDNEWCHANNEL:
        MOVEM.L   D3-D5/A2,-(SP)
        MOVE.W    $1C(SP),D2                    ; ID of the synthesizer
        MOVE.L    $18(SP),D4                    ; init
        MOVE.L    $14(SP),D3                    ; call-back routine
        MOVEQ     #-1,D0                        ; -1 = no globals
        CMP.L     SMGlobals,D0
        BNE.S     SNDNEWCHANNEL.globals
        JSR       initGlobals(PC)
        MOVE.W    D0,D5
        BEQ.S     SNDNEWCHANNEL.globals
        MOVE.W    D5,D0
        BRA.W     SNDNEWCHANNEL.exit            ; no memory
SNDNEWCHANNEL.globals:
        MOVEA.L   $1E(SP),A0
        MOVEA.L   (A0),A2
        CMPA.W    #0,A2
        BNE.S     SNDNEWCHANNEL.given           ; the program has its own record
        PEA       sndRecSize
        JSR       NewPtr(PC)
        MOVEA.L   D0,A1
        MOVEA.L   $22(SP),A0
        MOVEA.L   A1,A2
        MOVE.L    A2,(A0)                       ; the variable gets the channel
        ADDQ.L    #4,SP
        BNE.S     SNDNEWCHANNEL.made
        JSR       MemError(PC)
        BRA.W     SNDNEWCHANNEL.exit
SNDNEWCHANNEL.made:
        CLR.W     sndFlags(A2)
        ORI.W     #sfMade,sndFlags(A2)          ; SndDisposeChannel releases the record
        MOVE.W    #stdQLength,sndQLength(A2)
        BRA.S     SNDNEWCHANNEL.fill
        ; The program must set the length of the queue in its own record. The routine does not lock
        ; that record.
SNDNEWCHANNEL.given:
        TST.W     sndQLength(A2)
        BNE.S     SNDNEWCHANNEL.clear
        MOVE.W    #badChannel,D0
        BRA.S     SNDNEWCHANNEL.exit
SNDNEWCHANNEL.clear:
        CLR.W     sndFlags(A2)
        ANDI.W    #~sfMade,sndFlags(A2)         ; no effect, all flags are 0
SNDNEWCHANNEL.fill:
        ANDI.W    #~(sfQuiet+sfPause+sfSync+sfEmpty),sndFlags(A2)
        CLR.L     firstMod(A2)
        MOVE.L    D3,callBack(A2)
        CLR.L     userInfo(A2)
        CLR.L     sndWait(A2)
        MOVE.W    #-1,sndQHead(A2)              ; the queue is empty
        CLR.W     sndQTail(A2)
        TST.W     D2
        BEQ.S     SNDNEWCHANNEL.link            ; the program wants no synthesizer
        SUBQ.L    #2,SP
        MOVE.L    A2,-(SP)
        CLR.L     -(SP)
        MOVE.W    D2,-(SP)
        MOVE.L    D4,-(SP)
        _SndAddModifier                         ; the synthesizer is the first modifier stub
        MOVE.W    (SP)+,D0
        MOVE.W    D0,D5
        BEQ.S     SNDNEWCHANNEL.link
        ; On an error, a record made here goes away, but the variable keeps its address.
        MOVE.L    A2,-(SP)
        JSR       disposChannel(PC)
        MOVE.W    D5,D0
        ADDQ.L    #4,SP
        BRA.S     SNDNEWCHANNEL.exit
SNDNEWCHANNEL.link:
        MOVEA.L   SMGlobals,A0
        MOVE.L    smFirstChan(A0),nextChan(A2)
        MOVEA.L   SMGlobals,A0
        MOVE.L    A2,smFirstChan(A0)            ; the new channel is the first in the list
        CLR.W     D0
SNDNEWCHANNEL.exit:
        MOVE.W    D0,$22(SP)
        MOVEM.L   (SP)+,D3-D5/A2
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDA.L    #$E,SP                        ; remove the arguments
        JMP       (A0)
