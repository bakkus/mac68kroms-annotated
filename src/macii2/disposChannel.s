; disposChannel.s
; Takes a channel out of the list and releases its stubs, and also its record if sfMade is 1
; $0054F6-$0055AC
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; disposChannel                                                                             $0054F6
;
; Takes a channel out of the list and releases its stubs, and also its record if sfMade is 1. Each
; modifier gets a freeCmd first. If a modifier does not change this to a nullCmd, the stubs after it
; also get the command, thus more than one time. If no other channel uses the code of a 'snth'
; resource, the routine gives the resource its old lock state back.
;
; In:    4(SP).L  channel
; Out:   none
; Uses:  D0, D1, A0, A1
;---------------------------------------------------------------------------------------------------
disposChannel:
        LINK.W    A6,#-8
        MOVEM.L   D2-D4/A2-A4,-(SP)
        MOVEA.L   8(A6),A2
        MOVE.L    A2,-(SP)
        JSR       StripAddress(PC)
        MOVE.L    D0,D2                         ; compare the addresses without their flags
        MOVEA.L   SMGlobals,A3                  ; smFirstChan is at 0, as nextChan is
        ADDQ.L    #4,SP
        BRA.S     disposChannel.check
disposChannel.find:
        MOVE.L    nextChan(A3),-(SP)
        JSR       StripAddress(PC)
        CMP.L     D0,D2
        ADDQ.L    #4,SP
        BNE.S     disposChannel.next
        MOVE.L    nextChan(A2),nextChan(A3)     ; the channel before it gets the next channel
        BRA.S     disposChannel.modifiers
disposChannel.next:
        MOVEA.L   nextChan(A3),A3
disposChannel.check:
        TST.L     nextChan(A3)
        BNE.W     disposChannel.find
disposChannel.modifiers:
        MOVEQ     #freeCmd,D2
        MOVE.L    firstMod(A2),D3
        LEA       dcCmd(A6),A3
        BRA.S     disposChannel.checkStub
disposChannel.free:
        MOVE.W    D2,cmd(A3)
        MOVE.L    D3,-(SP)
        PEA       (A3)
        MOVE.L    A2,-(SP)
        JSR       processCommandFrom(PC)
        MOVEA.L   D3,A4
        MOVE.L    msCode(A4),-(SP)              ; the channel is out of the list, thus this finds only other channels
        JSR       findModifier(PC)
        TST.L     D0
        LEA       $10(SP),SP
        BNE.S     disposChannel.release         ; another channel uses the code
        MOVEA.L   D3,A0
        BTST      #0,msFlags(A0)
        BEQ.S     disposChannel.release         ; a routine of the program, not a resource
        MOVEA.L   D3,A4
        MOVE.B    msHState(A4),D0
        EXT.W     D0
        EXT.L     D0
        MOVE.L    D0,-(SP)
        MOVEA.L   D3,A4
        MOVE.L    msCode(A4),-(SP)
        JSR       RecoverHandle(PC)
        ADDQ.L    #4,SP
        MOVE.L    D0,-(SP)
        JSR       HSetState(PC)                 ; the state from before the lock
        ADDQ.L    #8,SP
disposChannel.release:
        MOVEA.L   D3,A4
        MOVE.L    msNext(A4),D4
        MOVE.L    D3,-(SP)
        JSR       DisposPtr(PC)
        ADDQ.L    #4,SP
        MOVE.L    D4,D3
disposChannel.checkStub:
        TST.L     D3
        BNE.W     disposChannel.free
        BTST      #0,sndFlags+1(A2)             ; bit of sfMade
        BEQ.S     disposChannel.done            ; the program made the record
        MOVE.L    A2,-(SP)
        JSR       DisposPtr(PC)
        ADDQ.L    #4,SP
disposChannel.done:
        MOVEM.L   -$20(A6),D2-D4/A2-A4
        UNLK      A6
        RTS
