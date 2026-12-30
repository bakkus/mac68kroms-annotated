; disposChannel.s
; Takes a channel out of the list and releases its stubs, and also its record if sfMade is 1
; $00F54E-$00F620
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; disposChannel                                                                             $00F54E
;
; Takes a channel out of the list and releases its stubs, and also its record if sfMade is 1. Each
; modifier gets a freeCmd first. If a modifier does not change this to a nullCmd, the stubs after it
; also get the command, thus more than one time. If no other channel uses the code of a 'snth'
; resource, the routine gives the resource its old lock state back.
;
; In:    4(SP).L  channel
; Out:   none
; Uses:  D0-D2, A0, A1 and what a synthesizer or a modifier changes
;---------------------------------------------------------------------------------------------------
disposChannel:
        LINK.W    A6,#-8
        MOVEM.L   D3/A3-A4,-(SP)
        MOVE.L    8(A6),-(SP)
        JSR       StripAddress(PC)
        MOVEA.L   D0,A3                         ; compare the addresses without their flags
        JSR       SMGlobalLoc(PC)
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0
        LEA       (A0),A4                       ; smFirstChan is at 0, as nextChan is
        ADDQ.L    #4,SP
        BRA.S     disposChannel.check
disposChannel.find:
        MOVE.L    (A4),-(SP)
        JSR       StripAddress(PC)
        CMPA.L    D0,A3
        ADDQ.L    #4,SP
        BNE.S     disposChannel.next
        MOVEA.L   8(A6),A0
        MOVE.L    (A0),(A4)                     ; the channel before it gets the next channel
        BRA.S     disposChannel.modifiers
disposChannel.next:
        MOVEA.L   (A4),A0
        LEA       (A0),A4
disposChannel.check:
        TST.L     (A4)
        BNE.S     disposChannel.find
disposChannel.modifiers:
        MOVEA.L   8(A6),A0
        MOVEA.L   firstMod(A0),A3
        BRA.S     disposChannel.checkStub
disposChannel.free:
        MOVE.W    #freeCmd,dcCmd(A6)
        MOVE.L    A3,-(SP)
        PEA       dcCmd(A6)
        MOVE.L    8(A6),-(SP)
        JSR       processCommandFrom(PC)
        MOVE.L    msCode(A3),-(SP)              ; the channel is out of the list, thus this finds only other channels
        JSR       findModifier(PC)
        TST.L     D0
        LEA       $10(SP),SP
        BNE.S     disposChannel.release         ; another channel uses the code
        MOVE.B    msFlags(A3),D0
        BTST      #0,D0
        BEQ.S     disposChannel.release         ; a routine of the program, not a resource
        MOVE.B    msHState(A3),D0
        EXT.W     D0
        EXT.L     D0
        MOVE.L    D0,-(SP)
        MOVE.L    msCode(A3),-(SP)
        JSR       RecoverHandle(PC)
        ADDQ.L    #4,SP
        MOVE.L    D0,-(SP)
        JSR       HSetState(PC)                 ; the state from before the lock
        ADDQ.L    #8,SP
disposChannel.release:
        MOVEA.L   msNext(A3),A4
        MOVE.L    A3,-(SP)
        JSR       DisposPtr(PC)
        ADDQ.L    #4,SP
        MOVEA.L   A4,A3
disposChannel.checkStub:
        MOVE.L    A3,D0
        BNE.S     disposChannel.free
        MOVEA.L   8(A6),A0
        MOVE.W    sndFlags(A0),D0
        BTST      #0,D0                         ; bit of sfMade
        BEQ.S     disposChannel.done            ; the program made the record
        MOVE.L    8(A6),-(SP)
        JSR       DisposPtr(PC)
        ADDQ.L    #4,SP
disposChannel.done:
        MOVEM.L   -$14(A6),D3/A3-A4
        UNLK      A6
        RTS
        DC.B      $8D,'disposChannel'           ; the name of the routine, for a debugger
        DC.W      0                             ; no constants follow the name
