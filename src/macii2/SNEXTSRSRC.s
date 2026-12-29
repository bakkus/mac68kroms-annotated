; SNEXTSRSRC.s
; Finds the next sResource after a given one, in all slots
; $003E9A-$003F10
;
; The start of SREADBYTE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SNEXTSRSRC                                                                                $003E9A
;
; Finds the next sResource after a given one, in all slots. It goes through the Slot Resource Table,
; and does not read the card. It leaves out each slot that has an error. The book also lists spHwDev
; as a result, but the routine does not set it.
;
; In:    A0           the parameter block (SpBlock)
;        spSlot, spId, spExtDev   the sResource before it. All 0 = start
; Out:   D0           0, or smNoMoresRsrcs = no more. Then the fields below are 0
;        spSlot, spId, spExtDev   the sResource
;        spSPointer   its list in the declaration ROM
;        spCategory to spDrvrHW   its type
;        spRefNum     the reference number of its driver
;        spIOReserved a reserved field of the table
; Uses:  D0, A1
; Doc:   Inside Macintosh V-443
;---------------------------------------------------------------------------------------------------
SNEXTSRSRC:
        MOVE.L    SRsrcTblPtr,spSPointer(A0)    ; search from the start of the table
        BSET      #fCkForNext,spFlags(A0)       ; the next one, not this one
SNEXTSRSRC.next:
        MOVEQ     #sSearchSRT,D0                ; spSPointer = the record in the table
        _SlotManager
        BNE.S     SNEXTSRSRC.noMore
        MOVEA.L   spSPointer(A0),A1
        MOVE.B    srtSlot(A1),spSlot(A0)
        MOVE.B    srtId(A1),spId(A0)
        MOVE.B    srtExtDev(A1),spExtDev(A0)
        MOVEQ     #sCkCardStat,D0
        _SlotManager
        BNE.S     SNEXTSRSRC.next               ; the card has an error: search on
        MOVE.L    srtSRsrcPtr(A1),spSPointer(A0)
        MOVE.L    srtCategory(A1),spCategory(A0) ; spCType too
        MOVE.L    srtDrvrSW(A1),spDrvrSW(A0)    ; spDrvrHW too
        MOVE.W    srtRefNum(A1),spRefNum(A0)
        MOVE.W    srtIOReserved(A1),spIOReserved(A0)
        BRA.S     SNEXTSRSRC.done
SNEXTSRSRC.noMore:
        CLR.B     spSlot(A0)
        CLR.B     spId(A0)
        CLR.B     spExtDev(A0)
        CLR.L     spSPointer(A0)
        CLR.L     spCategory(A0)
        CLR.L     spDrvrSW(A0)
        CLR.W     spRefNum(A0)
        CLR.W     spIOReserved(A0)
        MOVE.L    #smNoMoresRsrcs,D0
SNEXTSRSRC.done:
        RTS
