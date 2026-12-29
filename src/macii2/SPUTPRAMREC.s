; SPUTPRAMREC.s
; Writes the bytes of a slot into the parameter RAM of the clock chip
; $003DF8-$003E3E
;
; The start of SREADBYTE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SPUTPRAMREC                                                                               $003DF8
;
; Writes the bytes of a slot into the parameter RAM of the clock chip. The ID of the board is
; protected: only sInitPRAMRecs can write it, while the state of the slot is stateSDMInit.
;
; In:    A0           the parameter block (SpBlock)
;        spSlot       the slot
;        spSPointer   the 8 bytes, with the ID of the board first
; Out:   D0           0, or an error of sFindSInfoRecPtr
;        spResult     the sInfo record of the slot
; Uses:  D0-D2, A1
; Doc:   Inside Macintosh V-449
;---------------------------------------------------------------------------------------------------
SPUTPRAMREC:
        MOVEM.L   D3/A0,-(SP)
        MOVE.B    spSlot(A0),D1
        MOVEQ     #sFindSInfoRecPtr,D0
        _SlotManager
        BNE.W     SPUTPRAMREC.done
        MOVEA.L   (A0),A1                       ; A1 = the sInfo record
        MOVEQ     #0,D2
        MOVE.B    D1,D2
        SUBI.B    #sFirstSlot,D2
        MULU.W    #sizeSPRAMRec,D2
        ADDI.W    #smPRAMTop,D2                 ; D2 = the first byte in the parameter RAM
        MOVEA.L   spSPointer(A0),A0
        MOVEQ     #sizeSPRAMRec,D3
        CMPI.B    #stateSDMInit,siState(A1)
        BEQ.S     SPUTPRAMREC.write             ; sInitPRAMRecs: all 8 bytes
        ADDQ.W    #2,D2                         ; all others: do not write the ID of the board
        ADDQ.L    #2,A0
        SUBQ.W    #2,D3
SPUTPRAMREC.write:
        MOVE.L    D3,D0
        SWAP      D0                            ; high word: how many bytes
        MOVE.W    D2,D0                         ; low word: the first byte
        _WriteXPRam
        MOVEQ     #0,D0                         ; ignore the result of _WriteXPRam
SPUTPRAMREC.done:
        MOVEM.L   (SP)+,D3/A0
        RTS
