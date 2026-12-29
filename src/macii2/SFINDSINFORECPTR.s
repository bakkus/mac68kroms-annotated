; SFINDSINFORECPTR.s
; Finds the sInfo record of a slot, in the block of INITSDECLMGR
; $004E9C-$004EC4
;
; The start of SREADBYTE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SFINDSINFORECPTR                                                                          $004E9C
;
; Finds the sInfo record of a slot, in the block of INITSDECLMGR.
;
; In:    A0           the parameter block (SpBlock)
;        spSlot       the slot
; Out:   D0           0, or smSlotOOBErr = the slot is not $9 to $E
;        spResult     the record. No change after an error
; Uses:  D0, D1, A1
; Apple: OS/SlotMgr/SlotMgr.a:1866-1898 (FindsInfoRecPtr), in different code
; Doc:   Inside Macintosh V-455
;---------------------------------------------------------------------------------------------------
SFINDSINFORECPTR:
        MOVE.B    spSlot(A0),D1
        SUBQ.B    #8,D1                         ; 1 to 6 for the slots $9 to $E
        BLE.S     SFINDSINFORECPTR.badSlot
        CMPI.B    #sNumSlots,D1
        BLS.S     SFINDSINFORECPTR.goodSlot
SFINDSINFORECPTR.badSlot:
        MOVE.L    #smSlotOOBErr,D0
        BRA.S     SFINDSINFORECPTR.done
SFINDSINFORECPTR.goodSlot:
        EXT.W     D1
        LSL.W     #4,D1                         ; 16 bytes for each, after the 16 bytes with the bus error vector
        MOVEA.L   SInfoPtr,A1
        LEA       0(A1,D1.W),A1
        MOVE.L    A1,(A0)
        MOVEQ     #0,D0
SFINDSINFORECPTR.done:
        RTS
