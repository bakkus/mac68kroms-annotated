; pumpResource.s
; Plays the list in an 'snd ' resource: it adds each modifier to the channel, and then puts each
; command into the queue
; $0055C8-$00565C
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; pumpResource                                                                              $0055C8
;
; Plays the list in an 'snd ' resource: it adds each modifier to the channel, and then puts each
; command into the queue. The caller has locked the resource, because a command can have the address
; of data in it.
;
; In:    4(SP).L  channel
;        8(SP).L  handle of the resource
; Out:   D0.L  0, or the error of _SndAddModifier. An error of _SndDoCommand is lost
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh V, The Sound Manager, Sound Resources
;---------------------------------------------------------------------------------------------------
pumpResource:
        LINK.W    A6,#-8
        MOVEM.L   D2-D6/A2-A3,-(SP)
        MOVE.L    8(A6),D3                      ; channel
        MOVEA.L   $C(A6),A0
        MOVEA.L   (A0),A3
        LEA       4(A3),A2                      ; the first modifier: ID, 2 bytes, and init, 4 bytes
        MOVE.W    2(A3),D5                      ; number of modifiers
        BRA.S     pumpResource.checkModifiers
pumpResource.modifier:
        SUBQ.L    #2,SP                         ; the result
        MOVE.L    D3,-(SP)
        CLR.L     -(SP)                         ; no address: load a 'snth' resource
        MOVE.W    (A2),-(SP)                    ; its ID
        MOVE.L    2(A2),-(SP)                   ; init
        _SndAddModifier
        MOVE.W    (SP)+,D0
        MOVE.W    D0,D0
        BEQ.S     pumpResource.nextModifier
        BRA.S     pumpResource.exit             ; error
pumpResource.nextModifier:
        SUBQ.W    #1,D5
        ADDQ.L    #6,A2
pumpResource.checkModifiers:
        TST.W     D5
        BGT.W     pumpResource.modifier
        MOVE.L    #~dataOffsetFlag,D4
        MOVE.W    (A2),D5                       ; number of commands
        LEA       2(A2),A0
        MOVE.L    A0,D6                         ; the first command
        LEA       prCmd(A6),A2
        BRA.S     pumpResource.checkCommands
pumpResource.command:
        MOVEA.L   D6,A0
        ADDQ.L    #8,D6
        MOVEA.L   A2,A1
        MOVE.L    (A0)+,(A1)+                   ; a copy of the command
        MOVE.L    (A0)+,(A1)+
        MOVEQ     #0,D0
        MOVE.W    cmd(A2),D0
        ANDI.L    #dataOffsetFlag,D0
        BEQ.S     pumpResource.send             ; param2 is no offset
        MOVE.L    A3,D0
        ADD.L     D0,param2(A2)                 ; the offset from the start of the resource becomes an address
        MOVE.W    D4,D0
        AND.W     D0,cmd(A2)
pumpResource.send:
        SUBQ.L    #2,SP                         ; the result
        MOVE.L    D3,-(SP)
        PEA       (A2)
        CLR.B     -(SP)                         ; noWait = FALSE: wait if the queue is full
        _SndDoCommand
        MOVE.W    (SP)+,D0
        EXT.L     D0
        SUBQ.W    #1,D5
pumpResource.checkCommands:
        TST.W     D5
        BGT.W     pumpResource.command
        CLR.W     D0
pumpResource.exit:
        EXT.L     D0
        MOVEM.L   -$24(A6),D2-D6/A2-A3
        UNLK      A6
        RTS
