; SCKCARDSTAT.s
; Tests if the card in a slot is good
; $003FFC-$004020
;
; The start of SREADBYTE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SCKCARDSTAT                                                                               $003FFC
;
; Tests if the card in a slot is good. The record of the slot goes into a buffer on the stack.
;
; In:    A0           the parameter block (SpBlock)
;        spSlot       the slot
; Out:   D0           0 = good, or smCkStatusErr
;        spResult     the address of the buffer, which is not valid after the exit
; Uses:  D0, A1
; Apple: OS/SlotMgr/SlotMgr.a:2054-2081 (CkCardStat). There it has no copy of the record
; Doc:   Inside Macintosh V-450
;---------------------------------------------------------------------------------------------------
SCKCARDSTAT:
        SUBA.W    #$10,SP                       ; the size of an sInfo record
        MOVEA.L   SP,A1
        MOVE.L    A1,(A0)
        MOVEQ     #sReadInfo,D0
        _SlotManager
        BNE.S     SCKCARDSTAT.CardBad           ; no such slot
        TST.W     siInitStatusA(A1)             ; each value that is not 0 is an error
        BNE.S     SCKCARDSTAT.CardBad
        MOVEQ     #0,D0
        BRA.S     SCKCARDSTAT.Done
SCKCARDSTAT.CardBad:
        MOVE.L    #smCkStatusErr,D0
SCKCARDSTAT.Done:
        ADDA.W    #$10,SP
        RTS
