; SREADPRAMREC.s
; Reads the 8 bytes of a slot in the parameter RAM of the clock chip
; $003DB6-$003DF8
;
; The start of SREADBYTE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SREADPRAMREC                                                                              $003DB6
;
; Reads the 8 bytes of a slot in the parameter RAM of the clock chip. The first word is the ID of
; the board, and the 6 other bytes belong to the card. Slot 9 starts at byte $46.
;
; In:    A0           the parameter block (SpBlock)
;        spSlot       the slot, $9 to $E
;        spResult     a buffer of 8 bytes
; Out:   D0           0, or smSlotOOBErr = no such slot
; Uses:  D0-D2, A1
; Doc:   Inside Macintosh V-448
;---------------------------------------------------------------------------------------------------
SREADPRAMREC:
        MOVEM.L   D3/A0,-(SP)
        MOVE.B    spSlot(A0),D1
        MOVEA.L   (A0),A1                       ; the buffer
        CMPI.B    #sLastSlot,D1
        BHI.S     SREADPRAMREC.badSlot
        CMPI.B    #sFirstSlot,D1
        BCC.S     SREADPRAMREC.slotOK
SREADPRAMREC.badSlot:
        MOVE.L    #smSlotOOBErr,D0
        BRA.S     SREADPRAMREC.done
SREADPRAMREC.slotOK:
        MOVEQ     #0,D2
        MOVE.B    D1,D2
        SUBI.B    #sFirstSlot,D2
        MULU.W    #sizeSPRAMRec,D2
        ADDI.W    #smPRAMTop,D2                 ; D2 = the first byte in the parameter RAM
        MOVEA.L   A1,A0
        MOVE.L    #$80000,D0                    ; high word: 8 bytes
        MOVE.W    D2,D0                         ; low word: the first byte
        _ReadXPRam
        MOVEQ     #0,D0                         ; ignore the result of _ReadXPRam
SREADPRAMREC.done:
        MOVEM.L   (SP)+,D3/A0
        RTS
