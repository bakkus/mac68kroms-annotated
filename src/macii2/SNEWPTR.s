; SNEWPTR.s
; Makes a block that does not move
; $0047AA-$004808
;
; The start of SREADBYTE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SNEWPTR                                                                                   $0047AA
;
; Makes a block that does not move. The two flags select one of 4 calls of the Memory Manager. Apple
; removed this call from later versions.
;
; In:    A0           the parameter block (SpBlock)
;        spSize       the size
;        spFlags      fClear = 1: fill it with 0. fSys = 1: in the system heap, not in the current
;                     one
; Out:   D0.W         0, smNilsBlockErr = the size is 0, or smNewPErr = no memory
;        spResult     the block, 0 after an error
; Uses:  D0
;---------------------------------------------------------------------------------------------------
SNEWPTR:
        MOVE.L    A2,-(SP)
        CLR.L     (A0)
        MOVEA.L   A0,A2                         ; A2 = the parameter block: _NewPtr changes A0
        MOVE.L    spSize(A0),D0
        BNE.S     SNEWPTR.hasSize
        MOVE.W    #smNilsBlockErr,D0
        BRA.S     SNEWPTR.done
SNEWPTR.hasSize:
        BTST      #fClear,spFlags(A0)
        BNE.S     SNEWPTR.clear
        BTST      #fSys,spFlags(A0)
        BNE.S     SNEWPTR.system
        BRA.S     SNEWPTR.current
SNEWPTR.clear:
        BTST      #fSys,spFlags(A0)
        BNE.S     SNEWPTR.sysClear
        _NewPtrClear
        BEQ.S     SNEWPTR.good
        MOVE.W    #smNewPErr,D0
        BRA.S     SNEWPTR.done
SNEWPTR.system:
        _NewPtrSys
        BEQ.S     SNEWPTR.good
        MOVE.W    #smNewPErr,D0
        BRA.S     SNEWPTR.done
SNEWPTR.current:
        _NewPtr
        BEQ.S     SNEWPTR.good
        MOVE.W    #smNewPErr,D0
        BRA.S     SNEWPTR.done
SNEWPTR.sysClear:
        _NewPtrSysClear
        BEQ.S     SNEWPTR.good
        MOVE.W    #smNewPErr,D0
        BRA.S     SNEWPTR.done
SNEWPTR.good:
        MOVE.L    A0,(A2)
        MOVEQ     #0,D0
SNEWPTR.done:
        MOVEA.L   A2,A0
        MOVEA.L   (SP)+,A2
        RTS
