; PowerMgr.s
; Selector 'powr': the parts of the Power Manager
; $016AEE-$016B2A
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PowerMgr                                                                                  $016AEE
;
; Selector 'powr': the parts of the Power Manager. The answer is $F here: the Power Manager is there
; (bit 0). It can slow the processor (bit 1), stop the clock of the SCC (bit 2), and set the sound
; circuits to off (bit 3).
;
; Name:  Apple, GestaltFunction.a:902
; In:    4(SP).L  address of the answer
;        8(SP).L  the selector
; Out:   $C(SP).W  0
; Uses:  D0, D2, A0
; Apple: OS/Gestalt/GestaltFunction.a:892-921
;---------------------------------------------------------------------------------------------------
PowerMgr:
        MOVEA.L   ExpandMem,A0
        MOVEA.L   emGestalt(A0),A0
        MOVE.W    gesMachine(A0),D0
        CMPI.W    #gestaltPortable,D0
        BLT.S     PowerMgr.noPmgr               ; a machine before the Portable
        MOVE.W    #-$5761,D0                    ; the trap _Unimplemented ($A89F)
        _GetToolTrapAddress
        MOVE.L    A0,D2
        MOVE.L    #$A085,D0                     ; the trap _PMgrOp
        _GetOSTrapAddress
        CMP.L     A0,D2
        BEQ.S     PowerMgr.noPmgr               ; the trap has no routine
        MOVEQ     #$F,D0
        BRA.S     PowerMgr.pMgrDone
PowerMgr.noPmgr:
        MOVEQ     #0,D0
PowerMgr.pMgrDone:
        MOVEA.L   4(SP),A0
        MOVE.L    D0,(A0)
        CLR.W     $C(SP)                        ; no error
        MOVEA.L   (SP)+,A0
        ADDQ.L    #8,SP
        JMP       (A0)
