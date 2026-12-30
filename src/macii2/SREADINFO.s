; SREADINFO.s
; Copies the sInfo record of a slot to a buffer of the caller
; $003D92-$003DB6
;
; The start of SREADBYTE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SREADINFO                                                                                 $003D92
;
; Copies the sInfo record of a slot to a buffer of the caller. The record tells the state of the
; slot: its error, its byte lanes and the address of its list of sResources.
;
; In:    A0           the parameter block (SpBlock)
;        spSlot       the slot
;        spResult     a buffer of 16 bytes
; Out:   D0           0, or an error of sFindSInfoRecPtr
; Uses:  D0, D2, A1
; Apple: OS/SlotMgr/SlotMgr.a:609-663 (ReadSlotInfo)
; Doc:   Inside Macintosh V-446
;---------------------------------------------------------------------------------------------------
SREADINFO:
        MOVEM.L   A2,-(SP)
        MOVEA.L   (A0),A2                       ; A2 = the buffer
        MOVE.L    A2,-(SP)
        MOVEQ     #sFindSInfoRecPtr,D0
        _SlotManager
        BNE.W     SREADINFO.End
        MOVEA.L   (A0),A1                       ; A1 = the sInfo record
        MOVEQ     #$F,D2                        ; 16 bytes
SREADINFO.Repeat:
        MOVE.B    (A1)+,(A2)+
        DBF       D2,SREADINFO.Repeat
        MOVEQ     #0,D0
SREADINFO.End:
        MOVE.L    (SP)+,(A0)                    ; the buffer again
        MOVEM.L   (SP)+,A2
        RTS
