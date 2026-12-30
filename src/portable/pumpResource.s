; pumpResource.s
; Plays the list in an 'snd ' resource of format 1: it adds each modifier to the channel, and then
; puts each command into the queue
; $00F652-$00F6FA
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; pumpResource                                                                              $00F652
;
; Plays the list in an 'snd ' resource of format 1: it adds each modifier to the channel, and then
; puts each command into the queue. The caller has locked the resource, because a command can have
; the address of data in it.
;
; In:    4(SP).L  channel
;        8(SP).L  handle of the resource
; Out:   D0.W  0, or the error of _SndAddModifier. An error of _SndDoCommand is lost
; Uses:  D0-D2, A0, A1
; Doc:   Inside Macintosh V, The Sound Manager, Sound Resources
;---------------------------------------------------------------------------------------------------
pumpResource:
        LINK.W    A6,#-$C
        MOVEM.L   D3/D6-D7/A3-A4,-(SP)
        MOVEA.L   $C(A6),A0
        MOVEA.L   (A0),A4
        LEA       4(A4),A3                      ; the first modifier: ID, 2 bytes, and init, 4 bytes
        MOVE.W    2(A4),D7                      ; number of modifiers
        BRA.S     pumpResource.checkModifiers
pumpResource.modifier:
        SUBQ.L    #2,SP                         ; the result
        MOVE.L    8(A6),-(SP)
        MOVEQ     #0,D0
        MOVE.L    D0,-(SP)                      ; no address: load a 'snth' resource
        MOVE.W    (A3),-(SP)                    ; its ID
        MOVE.L    2(A3),-(SP)                   ; init
        _SndAddModifier
        MOVE.W    (SP)+,D6
        BEQ.S     pumpResource.nextModifier
        MOVE.W    D6,D0
        BRA.S     pumpResource.exit             ; error
pumpResource.nextModifier:
        SUBQ.W    #1,D7
        ADDA.W    #6,A3
pumpResource.checkModifiers:
        TST.W     D7
        BGT.S     pumpResource.modifier
        MOVE.W    (A3),D7                       ; number of commands
        MOVEA.L   A3,A0
        ADDQ.L    #2,A0
        MOVE.L    A0,prNext(A6)                 ; the first command
        BRA.S     pumpResource.checkCommands
pumpResource.command:
        MOVEA.L   prNext(A6),A0
        ADDQ.L    #8,prNext(A6)
        LEA       prCmd(A6),A1
        MOVE.L    (A0)+,(A1)+                   ; a copy of the command
        MOVE.L    (A0)+,(A1)+
        MOVEQ     #0,D0
        MOVE.W    prCmd(A6),D0
        MOVE.L    #dataOffsetFlag,D1
        AND.L     D0,D1
        BEQ.S     pumpResource.send             ; param2 is no offset
        MOVE.L    A4,D0
        ADD.L     D0,prCmd+param2(A6)           ; the offset from the start of the resource becomes an address
        ANDI.W    #~dataOffsetFlag&$FFFF,prCmd(A6)
pumpResource.send:
        SUBQ.L    #2,SP                         ; the result
        MOVE.L    8(A6),-(SP)
        PEA       prCmd(A6)
        MOVEQ     #0,D0
        MOVE.B    D0,-(SP)                      ; noWait = FALSE: wait if the queue is full
        _SndDoCommand
        ADDQ.L    #2,SP
        SUBQ.W    #1,D7
pumpResource.checkCommands:
        TST.W     D7
        BGT.S     pumpResource.command
        MOVEQ     #0,D0
pumpResource.exit:
        MOVEM.L   -$20(A6),D3/D6-D7/A3-A4
        UNLK      A6
        RTS
        DC.B      $8C,'pumpResource',0          ; the name of the routine, for a debugger
        DC.W      0                             ; no constants follow the name
