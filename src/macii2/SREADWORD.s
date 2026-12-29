; SREADWORD.s
; Reads a word from an entry of an sResource list
; $003BC6-$003BE2
;
; The start of SREADBYTE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SREADWORD                                                                                 $003BC6
;
; Reads a word from an entry of an sResource list. The word is the low half of the offset field.
;
; In:    A0           the parameter block (SpBlock)
;        spSPointer   the list
;        spId         the ID of the entry
; Out:   D0           0, or an error
;        spResult     the word, in the low word of this long. The high word is not correct
; Uses:  D0
; Apple: OS/SlotMgr/SlotMgr.a:270-316 (ReadSlotWord)
; Doc:   Inside Macintosh V-445
;---------------------------------------------------------------------------------------------------
SREADWORD:
        MOVE.L    spSPointer(A0),-(SP)          ; sOffsetData moves it to the entry
        CLR.W     spResult+2(A0)
        MOVEQ     #sOffsetData,D0
        _SlotManager
        BNE.S     SREADWORD.done                ; an error, for example no such entry
        MOVE.W    spOffsetData+2(A0),spResult+2(A0)
        MOVEQ     #0,D0
SREADWORD.done:
        MOVE.L    (SP)+,spSPointer(A0)          ; the list again
        RTS
