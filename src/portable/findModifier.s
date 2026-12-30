; findModifier.s
; Looks in all channels for a modifier stub with this code
; $00F4EA-$00F54E
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; findModifier                                                                              $00F4EA
;
; Looks in all channels for a modifier stub with this code.
;
; In:    4(SP).L  address of the code
; Out:   D0.L  the first stub that has this code, or 0
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
findModifier:
        LINK.W    A6,#-4
        MOVEM.L   D3/A3-A4,-(SP)
        MOVE.L    8(A6),-(SP)
        JSR       StripAddress(PC)
        MOVE.L    D0,fdCode(A6)                 ; compare the addresses without their flags
        JSR       SMGlobalLoc(PC)
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0
        MOVEA.L   (A0),A4                       ; smFirstChan
        ADDQ.L    #4,SP
        BRA.S     findModifier.checkChan
findModifier.nextChan:
        MOVEA.L   firstMod(A4),A3
        BRA.S     findModifier.checkStub
findModifier.stub:
        MOVE.L    msCode(A3),-(SP)
        JSR       StripAddress(PC)
        CMP.L     fdCode(A6),D0
        ADDQ.L    #4,SP
        BNE.S     findModifier.nextStub
        MOVE.L    A3,D0                         ; this stub has the code
        BRA.S     findModifier.exit
findModifier.nextStub:
        MOVEA.L   msNext(A3),A3
findModifier.checkStub:
        MOVE.L    A3,D0
        BNE.S     findModifier.stub
        MOVEA.L   nextChan(A4),A4
findModifier.checkChan:
        MOVE.L    A4,D0
        BNE.S     findModifier.nextChan
        MOVEQ     #0,D0                         ; no channel has the code
findModifier.exit:
        MOVEM.L   -$10(A6),D3/A3-A4
        UNLK      A6
        RTS
        DC.B      $8C,'findModifier',0          ; the name of the routine, for a debugger
        DC.W      0                             ; no constants follow the name
