; SPTRTOSLOT.s
; Gets the number of the slot from an address in the declaration ROM of a card
; $004E4C-$004E9C
;
; The start of SREADBYTE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SPTRTOSLOT                                                                                $004E4C
;
; Gets the number of the slot from an address in the declaration ROM of a card. The address must
; have the form $Fsxxxxxx, with s = the slot.
;
; In:    A0           the parameter block (SpBlock)
;        spSPointer   the address
; Out:   D0           0, or smsPointerNil = 0, smBadsPtrErr = a different form, smSlotOOBErr =
;                     the slot is not $9 to $E
;        spSlot       the slot
; Uses:  D0-D2
; Apple: OS/SlotMgr/SlotMgr.a:1947-2006 (PtrToSlot), in different code: there slot 0 is good too
; Doc:   Inside Macintosh V-451
;---------------------------------------------------------------------------------------------------
SPTRTOSLOT:
        MOVE.L    spSPointer(A0),D1
        BNE.S     SPTRTOSLOT.notNil
        MOVE.L    #smsPointerNil,D0
        BRA.S     SPTRTOSLOT.done
SPTRTOSLOT.notNil:
        ANDI.L    #$F0000000,D1
        CMPI.L    #-$10000000,D1
        BEQ.S     SPTRTOSLOT.goodForm
        MOVE.L    #smBadsPtrErr,D0
        BRA.S     SPTRTOSLOT.done
SPTRTOSLOT.goodForm:
        MOVE.L    spSPointer(A0),D1
        SWAP      D1
        LSR.L     #8,D1
        MOVE.B    D1,D2                         ; $Fs
        ANDI.B    #$F,D2
        ANDI.B    #$F,D1
        SUBQ.B    #8,D2                         ; 1 to 6 for the slots $9 to $E
        BLE.S     SPTRTOSLOT.badSlot
        CMPI.B    #sNumSlots,D2
        BLS.S     SPTRTOSLOT.goodSlot
SPTRTOSLOT.badSlot:
        MOVE.L    #smSlotOOBErr,D0
        BRA.S     SPTRTOSLOT.done
SPTRTOSLOT.goodSlot:
        MOVE.B    D1,spSlot(A0)
        MOVEQ     #0,D0
SPTRTOSLOT.done:
        RTS
