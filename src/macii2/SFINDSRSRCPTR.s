; SFINDSRSRCPTR.s
; Finds the list of an sResource in the declaration ROM. It searches the directory of the card, and
; not the table in RAM
; $004EC4-$004EDA
;
; The start of SREADBYTE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SFINDSRSRCPTR                                                                             $004EC4
;
; Finds the list of an sResource in the declaration ROM. It searches the directory of the card, and
; not the table in RAM.
;
; In:    A0           the parameter block (SpBlock)
;        spSlot, spId the sResource
; Out:   D0           0, or an error
;        spSPointer   the list, 0 after an error
; Uses:  D0, A1
; Apple: OS/SlotMgr/SlotMgr.a:1901-1943 (FindsRsrcPtr). There it uses the table in RAM
;---------------------------------------------------------------------------------------------------
SFINDSRSRCPTR:
        CLR.L     spSPointer(A0)
        MOVEQ     #sFindSInfoRecPtr,D0
        _SlotManager
        BNE.S     SFINDSRSRCPTR.done
        MOVEA.L   (A0),A1
        MOVE.L    (A1),spSPointer(A0)           ; siDirPtr: the directory. It is 0 for a slot without a good declaration ROM
        MOVEQ     #sFindStruct,D0
        _SlotManager
SFINDSRSRCPTR.done:
        RTS
