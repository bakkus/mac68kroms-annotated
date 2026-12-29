; SREADLONG.s
; Reads a long from the declaration ROM
; $003BE2-$003C00
;
; The start of SREADBYTE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SREADLONG                                                                                 $003BE2
;
; Reads a long from the declaration ROM. A long does not fit in the entry of the list, thus the
; entry has its offset. The long at that place looks the same as the size of an sBlock, and
; sReadPBSize can read it.
;
; In:    A0           the parameter block (SpBlock)
;        spSPointer   the list
;        spId         the ID of the entry
; Out:   D0           0, or an error
;        spResult     the long
; Uses:  D0
; Apple: OS/SlotMgr/SlotMgr.a:320-366 (ReadSlotLong)
; Doc:   Inside Macintosh V-445
;---------------------------------------------------------------------------------------------------
SREADLONG:
        MOVE.L    spSPointer(A0),-(SP)          ; sReadPBSize moves it
        CLR.L     (A0)
        BCLR      #fCkReserved,spFlags(A0)      ; all 4 bytes are data: the first need not be 0
        MOVEQ     #sReadPBSize,D0
        _SlotManager
        BNE.S     SREADLONG.done
        MOVE.L    spSize(A0),(A0)               ; spResult = the "size"
        MOVEQ     #0,D0
SREADLONG.done:
        MOVE.L    (SP)+,spSPointer(A0)          ; the list again
        RTS
