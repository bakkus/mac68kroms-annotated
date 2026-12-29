; findModifier.s
; Looks in all channels for a modifier stub with this code
; $0054AA-$0054F6
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; findModifier                                                                              $0054AA
;
; Looks in all channels for a modifier stub with this code.
;
; In:    4(SP).L  address of the code
; Out:   D0.L  the first stub that has this code, or 0
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
findModifier:
        MOVEM.L   D2/A2-A3,-(SP)
        MOVE.L    $10(SP),D0
        MOVE.L    D0,-(SP)
        JSR       StripAddress(PC)
        MOVE.L    D0,D2                         ; compare the addresses without their flags
        MOVEA.L   SMGlobals,A0
        MOVEA.L   (A0),A3                       ; the first channel
        ADDQ.L    #4,SP
        BRA.S     findModifier.checkChannel
findModifier.channel:
        MOVEA.L   firstMod(A3),A2
        BRA.S     findModifier.checkStub
findModifier.stub:
        MOVE.L    msCode(A2),-(SP)
        JSR       StripAddress(PC)
        CMP.L     D0,D2
        ADDQ.L    #4,SP
        BNE.S     findModifier.nextStub
        BRA.S     findModifier.found            ; this stub has the code
findModifier.nextStub:
        MOVEA.L   msNext(A2),A2
findModifier.checkStub:
        MOVE.L    A2,D0
        BNE.W     findModifier.stub
        MOVEA.L   nextChan(A3),A3
findModifier.checkChannel:
        MOVE.L    A3,D0
        BNE.W     findModifier.channel
        MOVEQ     #0,D0                         ; no channel has the code
        MOVEA.L   D0,A2
findModifier.found:
        MOVE.L    A2,D0
        MOVEM.L   (SP)+,D2/A2-A3
        RTS
