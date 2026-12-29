; SREADFHEADER.s
; Copies the format block of a card to a buffer
; $003E3E-$003E9A
;
; The start of SREADBYTE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SREADFHEADER                                                                              $003E3E
;
; Copies the format block of a card to a buffer. It is the last 20 bytes of the declaration ROM, at
; the highest address of the slot.
;
; In:    A0           the parameter block (SpBlock)
;        spSlot       the slot
;        spResult     a buffer of 20 bytes
; Out:   D0           0, or an error
;        spSPointer   the first byte of the format block in the ROM
;        spSize       20
; Uses:  D0-D2
; Apple: OS/SlotMgr/SlotMgr.a:2009-2050 (ReadFHeader). There the sInfo record has the full address
; Doc:   Inside Macintosh V-449
;---------------------------------------------------------------------------------------------------
SREADFHEADER:
        MOVEM.L   D3/A2-A4,-(SP)
        MOVEA.L   (A0),A4                       ; A4 = the buffer
        MOVE.L    A4,-(SP)
        MOVEQ     #sFindSInfoRecPtr,D0
        _SlotManager
        BNE.W     SREADFHEADER.done
        MOVEA.L   (A0),A3                       ; A3 = the sInfo record
        ; The address is $FsFFFFxx: s = the slot, xx = siTopOfROM. It is the address
        ; of the last byte of the declaration ROM.
        ; A read of it needs 32-bit addresses.
        MOVEA.L   #-$F000100,A2
        MOVE.B    spSlot(A0),D2
        MOVEQ     #0,D1
        MOVE.B    D2,D1
        SWAP      D1
        LSL.L     #8,D1                         ; $0s000000
        MOVE.B    siTopOfROM(A3),D1
        ADDA.L    D1,A2
        NOP                                     ; free space: version 1 of this ROM made a 24-bit address, with more instructions
        NOP
        MOVE.L    A2,spSPointer(A0)             ; the last byte of the format block
        MOVE.L    #-$13,spOffsetData(A0)        ; back to its first byte
        MOVE.B    siCPUByteLanes(A3),spByteLanes(A0)
        MOVEQ     #sCalcSPointer,D0
        _SlotManager
        BNE.S     SREADFHEADER.done
        MOVE.L    #$14,spSize(A0)               ; the size of the format block
        MOVE.L    A4,(A0)
        MOVEQ     #sReadStruct,D0
        _SlotManager
SREADFHEADER.done:
        MOVE.L    (SP)+,(A0)                    ; the buffer again
        MOVEM.L   (SP)+,D3/A2-A4
        RTS
