; SRSRCINFO.s
; Gives the data of one sResource, for example the reference number of its driver
; $003F82-$003FE4
;
; The start of SREADBYTE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SRSRCINFO                                                                                 $003F82
;
; Gives the data of one sResource, for example the reference number of its driver.
;
; In:    A0           the parameter block (SpBlock)
;        spSlot, spId, spExtDev   the sResource
; Out:   D0           0, or smNoMoresRsrcs = it is not in the table, or its slot has an error.
;                     Then the fields below and spExtDev are 0
;        spSPointer   its list in the declaration ROM
;        spCategory to spDrvrHW   its type
;        spRefNum     the reference number of its driver
;        spIOReserved a reserved field of the table
; Uses:  D0, A1
; Doc:   Inside Macintosh V-442
;---------------------------------------------------------------------------------------------------
SRSRCINFO:
        MOVE.L    SRsrcTblPtr,spSPointer(A0)    ; search from the start of the table
        BCLR      #fCkForNext,spFlags(A0)       ; this one, not the next
        MOVEQ     #sSearchSRT,D0                ; spSPointer = the record in the table
        _SlotManager
        BNE.S     SRSRCINFO.notFound
        MOVEQ     #sCkCardStat,D0
        _SlotManager
        BNE.S     SRSRCINFO.notFound
        MOVEA.L   spSPointer(A0),A1
        MOVE.L    srtCategory(A1),spCategory(A0) ; spCType too
        MOVE.L    srtDrvrSW(A1),spDrvrSW(A0)    ; spDrvrHW too
        MOVE.W    srtRefNum(A1),spRefNum(A0)
        MOVE.W    srtIOReserved(A1),spIOReserved(A0)
        MOVE.L    srtSRsrcPtr(A1),spSPointer(A0)
        MOVE.B    srtExtDev(A1),spExtDev(A0)
        BRA.S     SRSRCINFO.done
SRSRCINFO.notFound:
        CLR.L     spCategory(A0)
        CLR.L     spDrvrSW(A0)
        CLR.W     spRefNum(A0)
        CLR.W     spIOReserved(A0)
        CLR.L     spSPointer(A0)
        CLR.B     spExtDev(A0)
        MOVE.L    #smNoMoresRsrcs,D0
SRSRCINFO.done:
        RTS
