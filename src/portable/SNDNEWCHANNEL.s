; SNDNEWCHANNEL.s
; _SndNewChannel: prepares a channel and puts it at the start of the list
; $00FB36-$00FC32
;
; The start of CallPascal.s also tells about this file.
;
; FAULTS. SNDNEWCHANNEL has a fault.

;---------------------------------------------------------------------------------------------------
; SNDNEWCHANNEL                                                                             $00FB36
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
; Uses:  D0-D2, A0, A1 and what a synthesizer or a modifier changes
; Doc:   Inside Macintosh V, The Sound Manager, Sound Manager Routines
;---------------------------------------------------------------------------------------------------
SNDNEWCHANNEL:
        LINK.W    A6,#0
        MOVEM.L   D6-D7/A3-A4,-(SP)
        MOVE.W    $10(A6),D6                    ; ID of the synthesizer
        MOVEA.L   $12(A6),A4                    ; address of the variable
        JSR       SMGlobalLoc(PC)
        MOVEA.L   D0,A0
        MOVEQ     #-1,D0                        ; -1 = no globals
        CMP.L     (A0),D0
        BNE.S     SNDNEWCHANNEL.globals
        JSR       initGlobals(PC)
        MOVE.W    D0,D7
        BEQ.S     SNDNEWCHANNEL.globals
        MOVE.W    D7,$16(A6)
        BRA.W     SNDNEWCHANNEL.exit            ; no memory
SNDNEWCHANNEL.globals:
        MOVEA.L   (A4),A3
        MOVE.L    A3,D0
        BNE.S     SNDNEWCHANNEL.given           ; the program has its own record
        PEA       sndRecSize
        JSR       NewPtr(PC)
        MOVE.L    D0,(A4)                       ; the variable gets the channel
        MOVEA.L   D0,A3
        MOVE.L    A3,D0
        ADDQ.L    #4,SP
        BNE.S     SNDNEWCHANNEL.made
        JSR       MemError(PC)
        MOVE.W    D0,$16(A6)
        BRA.W     SNDNEWCHANNEL.exit
SNDNEWCHANNEL.made:
        CLR.W     sndFlags(A3)
        ORI.W     #sfMade,sndFlags(A3)          ; SndDisposeChannel releases the record
        MOVE.W    #stdQLength,sndQLength(A3)
        BRA.S     SNDNEWCHANNEL.fill
        ; The program must set the length of the queue in its own record. The routine does not lock
        ; that record.
SNDNEWCHANNEL.given:
        TST.W     sndQLength(A3)
        BNE.S     SNDNEWCHANNEL.clear
        MOVE.W    #badChannel,$16(A6)
        BRA.S     SNDNEWCHANNEL.exit
SNDNEWCHANNEL.clear:
        CLR.W     sndFlags(A3)
        ANDI.W    #~sfMade,sndFlags(A3)         ; no effect, all flags are 0
SNDNEWCHANNEL.fill:
        ANDI.W    #~(sfQuiet+sfPause+sfSync+sfEmpty),sndFlags(A3)
        MOVEQ     #0,D0
        MOVE.L    D0,firstMod(A3)
        MOVE.L    8(A6),callBack(A3)
        MOVE.L    D0,userInfo(A3)
        MOVE.L    D0,sndWait(A3)
        MOVE.W    #-1,sndQHead(A3)              ; the queue is empty
        CLR.W     sndQTail(A3)
        TST.W     D6
        BEQ.S     SNDNEWCHANNEL.link            ; the program wants no synthesizer
        SUBQ.L    #2,SP
        MOVE.L    A3,-(SP)
        MOVEQ     #0,D0
        MOVE.L    D0,-(SP)
        MOVE.W    D6,-(SP)
        MOVE.L    $C(A6),-(SP)                  ; init
        _SndAddModifier                         ; the synthesizer is the first modifier stub
        MOVE.W    (SP)+,D7
        BEQ.S     SNDNEWCHANNEL.link
        ; On an error, a record made here goes away, but the variable keeps its address.
        MOVE.L    A3,-(SP)
        JSR       disposChannel(PC)
        MOVE.W    D7,$16(A6)
        ADDQ.L    #4,SP
        BRA.S     SNDNEWCHANNEL.exit
SNDNEWCHANNEL.link:
        JSR       SMGlobalLoc(PC)
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0
        MOVE.L    smFirstChan(A0),nextChan(A3)
        JSR       SMGlobalLoc(PC)
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0
        MOVE.L    A3,smFirstChan(A0)            ; the new channel is the first in the list
        CLR.W     $16(A6)
SNDNEWCHANNEL.exit:
        MOVEM.L   -$10(A6),D6-D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDA.W    #$E,SP                        ; remove the arguments
        JMP       (A0)
        DC.B      $8D,'SNDNEWCHANNEL'           ; the name of the routine, for a debugger
        DC.W      0                             ; no constants follow the name
