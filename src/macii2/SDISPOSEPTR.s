; SDISPOSEPTR.s
; Disposes of a block that a call of the Slot Manager made
; $003FE4-$003FFC
;
; The start of SREADBYTE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SDISPOSEPTR                                                                               $003FE4
;
; Disposes of a block that a call of the Slot Manager made.
;
; In:    A0           the parameter block (SpBlock)
;        spSPointer   the block
; Out:   D0           0, or smDisposePErr
; Uses:  D0
; Apple: OS/SlotMgr/SlotMgr.a:669-708 (SlotDisposPtr)
;---------------------------------------------------------------------------------------------------
SDISPOSEPTR:
        MOVEM.L   A0,-(SP)
        MOVEA.L   spSPointer(A0),A0
        _DisposPtr
        BEQ.S     SDISPOSEPTR.done
        MOVE.L    #smDisposePErr,D0
SDISPOSEPTR.done:
        MOVEM.L   (SP)+,A0
        RTS
