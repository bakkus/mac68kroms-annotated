; SFINDSTRUCT.s
; Finds the data of an entry of an sResource list
; $003CE8-$003CFA
;
; The start of SREADBYTE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SFINDSTRUCT                                                                               $003CE8
;
; Finds the data of an entry of an sResource list. The entry has an offset from itself to the data.
;
; In:    A0           the parameter block (SpBlock)
;        spSPointer   the list
;        spId         the ID of the entry
; Out:   D0           0, or an error
;        spSPointer   the data in the declaration ROM. 0 if sOffsetData gives an error
; Uses:  D0
; Apple: OS/SlotMgr/SlotMgr.a:501-526 (FindSlotStruct)
; Doc:   Inside Macintosh V-446
;---------------------------------------------------------------------------------------------------
SFINDSTRUCT:
        MOVEQ     #sOffsetData,D0               ; spOffsetData = the offset, spSPointer = the entry
        _SlotManager
        BEQ.S     SFINDSTRUCT.found
        CLR.L     spSPointer(A0)                ; an error: no address
        BRA.S     SFINDSTRUCT.Done
SFINDSTRUCT.found:
        MOVEQ     #sCalcSPointer,D0             ; the entry + the offset, counted in bytes of the ROM
        _SlotManager
SFINDSTRUCT.Done:
        RTS
