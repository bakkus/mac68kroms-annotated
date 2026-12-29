; SCARDCHANGED.s
; Tells if a different card is in a slot since the last start
; $004564-$004580
;
; The start of SREADBYTE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SCARDCHANGED                                                                              $004564
;
; Tells if a different card is in a slot since the last start. INITPRAMRECS sets the flag when the
; ID of the board does not agree with the parameter RAM, and also for a slot without a good card.
;
; In:    A0           the parameter block (SpBlock)
;        spSlot       the slot
; Out:   D0           0, also if there is no such slot
;        spResult     its last byte: $FF = a different card, or no good card, 0 = the same.
;                     The 3 other bytes are part of the address of the sInfo record
; Uses:  D0, D2, A1
; Apple: OS/SlotMgr/SlotMgr.a:940-970 (CardChanged). There the flag is bit 1
; Doc:   Inside Macintosh V-452
;---------------------------------------------------------------------------------------------------
SCARDCHANGED:
        CLR.B     spResult+3(A0)
        MOVEQ     #sFindSInfoRecPtr,D0
        _SlotManager
        BNE.S     SCARDCHANGED.done
        MOVEA.L   (A0),A1
        MOVE.B    siStatusFlags(A1),D2
        ANDI.B    #1,D2                         ; bit 0: a different card, or no good card
        SNE       spResult+3(A0)
SCARDCHANGED.done:
        MOVEQ     #0,D0
        RTS
