; INITPRAMRECS.s
; Compares the card in each slot with its record in the parameter RAM
; $004A78-$004B86
;
; The start of SREADBYTE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; INITPRAMRECS                                                                              $004A78
;
; Compares the card in each slot with the parameter RAM, which has the ID of the board that was in
; the slot at the last start. For a different card, it writes the new ID and the first settings of
; the card, and sets the flag for SCARDCHANGED. For an empty slot or a bad card, it writes zeros.
;
; In:    A0           the parameter block (SpBlock). Its fields need no values
; Out:   D0           0
;        siInitStatusA, siStatusFlags, siState, siTOConst   in the sInfo record of each slot
; Uses:  D0, D2, A1
; Apple: OS/SlotMgr/SlotMgrInit.a:1041-1149 (InitsPRAM), in different code
; Doc:   Inside Macintosh V-454
;---------------------------------------------------------------------------------------------------
INITPRAMRECS:
        BRA.W     InitPRAMBody

;---------------------------------------------------------------------------------------------------
; CkBoardID                                                                                 $004A7C
;
; Reads the ID of the board in a slot, and compares it with the ID in the parameter RAM. It also
; takes the number of tries for a read (timeOutConst), if the card has one.
;
; In:    A0           the parameter block (SpBlock)
;        D2.B         the slot
;        A1           its sInfo record
;        A3           a buffer of 8 bytes
; Out:   D0.W         0, or smBadBoardId = a different card, smNoBoardSRsrc,
;                     smNoBoardId, smGetPRErr. The condition codes agree with it
;        D3.W         the ID of the board
;        spSPointer   the list of the board sResource
; Uses:  D0, D3
; Name:  ours
;---------------------------------------------------------------------------------------------------
CkBoardID:
        MOVE.L    #$10000,spCategory(A0)        ; spCategory = catBoard, spCType = typBoard
        CLR.L     spDrvrSW(A0)
        CLR.B     spTBMask(A0)                  ; all 4 words must agree
        MOVE.B    D2,spSlot(A0)
        CLR.B     spId(A0)
        CLR.B     spExtDev(A0)
        MOVEQ     #sNextTypeSRsrc,D0
        _SlotManager
        BNE.S     CkBoardID.noBoard
        CMP.B     spSlot(A0),D2                 ; it must be in this slot, not in a later one
        BEQ.S     CkBoardID.gotBoard
CkBoardID.noBoard:
        MOVE.W    #smNoBoardSRsrc,D0
        MOVE.B    D2,spSlot(A0)
        BRA.W     CkBoardID.done
CkBoardID.gotBoard:
        MOVE.B    #timeOutConst,spId(A0)
        MOVEQ     #sReadWord,D0
        _SlotManager
        BNE.S     CkBoardID.boardId             ; the card has none: keep defaultTO
        MOVE.W    spResult+2(A0),siTOConst(A1)
CkBoardID.boardId:
        MOVE.B    #boardId,spId(A0)
        MOVEQ     #sReadWord,D0
        _SlotManager
        BEQ.S     CkBoardID.gotId
        MOVE.W    #smNoBoardId,D0
        BRA.S     CkBoardID.done
CkBoardID.gotId:
        MOVE.W    spResult+2(A0),D3
        MOVE.L    A3,(A0)                       ; the buffer
        MOVEQ     #sReadPRAMRec,D0
        _SlotManager
        BEQ.S     CkBoardID.compare
        MOVE.W    #smGetPRErr,D0
        BRA.S     CkBoardID.done
CkBoardID.compare:
        CMP.W     (A3),D3                       ; the first word is the ID at the last start
        BEQ.S     CkBoardID.same
        MOVE.W    #smBadBoardId,D0
        BRA.S     CkBoardID.done
CkBoardID.same:
        MOVEQ     #0,D0
CkBoardID.done:
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; SetSlotPRAM                                                                               $004AF6
;
; Writes the 8 bytes of a slot in the parameter RAM: the ID of the board, and 6 bytes from the entry
; pRAMInitData of the card. If the card has no such entry, or for an ID of 0, the 6 bytes are 0. The
; code of INITPRAMRECS starts after it, at InitPRAMBody.
;
; In:    A0           the parameter block (SpBlock)
;        spSlot       the slot
;        spSPointer   the list of the board sResource, if D3 is not 0
;        D3.W         the ID of the board, or 0 = no good card
;        A1           the sInfo record of the slot. Its siState must be stateSDMInit: SPUTPRAMREC
;                     then writes the ID too
; Out:   siStatusFlags   bit 0 = 1. If there is no memory, nothing changes
; Uses:  D0, A2
; Name:  ours
;---------------------------------------------------------------------------------------------------
SetSlotPRAM:
        TST.W     D3
        BEQ.S     SetSlotPRAM.zeros
        MOVE.B    #pRAMInitData,spId(A0)
        MOVEQ     #sGetBlock,D0                 ; 2 free bytes and the 6 bytes, see figure 8-9 of the book
        _SlotManager
        BEQ.S     SetSlotPRAM.write
SetSlotPRAM.zeros:
        MOVE.L    #sizeSPRAMRec,spSize(A0)
        BSET      #fClear,spFlags(A0)
        BCLR      #fSys,spFlags(A0)
        MOVEQ     #sNewPtr,D0
        _SlotManager
        BNE.S     SetSlotPRAM.done
SetSlotPRAM.write:
        MOVEA.L   (A0),A2
        MOVE.W    D3,(A2)                       ; the ID of the board
        MOVE.L    A2,spSPointer(A0)
        MOVEQ     #sPutPRAMRec,D0
        _SlotManager
        MOVEQ     #sDisposePtr,D0
        _SlotManager
        ORI.B     #1,siStatusFlags(A1)          ; a different card, or no good card
SetSlotPRAM.done:
        RTS
InitPRAMBody:
        ; The code of INITPRAMRECS. D2 = the slot.
        MOVEM.L   D3/A0/A2-A3,-(SP)
        SUBQ.W    #8,SP                         ; A3 = 8 bytes for the record of the parameter RAM
        MOVEA.L   SP,A3
        MOVEQ     #sFirstSlot,D2
SetSlotPRAM.nextSlot:
        MOVE.B    D2,spSlot(A0)
        MOVEQ     #sFindSInfoRecPtr,D0
        _SlotManager
        BNE.S     SetSlotPRAM.slotDone
        MOVEA.L   (A0),A1
        TST.W     siInitStatusA(A1)
        BEQ.S     SetSlotPRAM.cardOK
        MOVEQ     #0,D3                         ; no good card: zeros
        BRA.S     SetSlotPRAM.writePRAM
SetSlotPRAM.cardOK:
        BSR.W     CkBoardID
        CMPI.W    #smBadBoardId,D0
        BEQ.W     SetSlotPRAM.writePRAM         ; a different card: its ID is in D3
        MOVE.W    D0,siInitStatusA(A1)
        BEQ.S     SetSlotPRAM.slotDone          ; the same card: do not write
        MOVEQ     #0,D3                         ; the card has no ID: zeros
SetSlotPRAM.writePRAM:
        BSR.S     SetSlotPRAM
SetSlotPRAM.slotDone:
        ADDQ.W    #1,D2
        MOVE.B    #statePRAMInit,siState(A1)
        CMPI.B    #sLastSlot,D2
        BLE.S     SetSlotPRAM.nextSlot
        MOVEQ     #0,D0
        ADDQ.W    #8,SP
        MOVEM.L   (SP)+,D3/A0/A2-A3
        RTS
