; SUPDATESRT.s
; Puts the reference number of a driver into the record of its sResource
; $004C00-$004CF4
;
; The start of SREADBYTE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SUPDATESRT                                                                                $004C00
;
; Puts the reference number of a driver into the record of its sResource. The Device Manager calls
; it when a driver of a card opens or closes. If the table has no such record, the routine adds one:
; a driver can have more than one external device, and each gets its own record.
;
; In:    A0           the parameter block (SpBlock)
;        spSlot, spId, spExtDev   the sResource
;        spRefNum     the reference number, 0 = closed
;        spIOReserved a value for the reserved field
; Out:   D0           0, or smSRTOvrFlErr = no space in the table
; Uses:  D0, A1
; Doc:   Inside Macintosh V-454
;---------------------------------------------------------------------------------------------------
SUPDATESRT:
        MOVEM.L   A2-A5,-(SP)
        SUBQ.W    #8,SP
        MOVEA.L   SP,A5                         ; A5 = 8 bytes for a type
        MOVE.B    spId(A0),-(SP)
        MOVEA.L   A0,A3                         ; A3 = the parameter block
        MOVE.L    SRsrcTblPtr,spSPointer(A0)
        BCLR      #fCkForNext,spFlags(A0)
        MOVEQ     #sSearchSRT,D0
        _SlotManager
        BNE.S     SUPDATESRT.new
        MOVEA.L   spSPointer(A0),A2             ; A2 = the record
        BRA.W     SUPDATESRT.setRefNum
        ; Not in the table. A4 = the place for a new record, which keeps the order.
SUPDATESRT.new:
        MOVEA.L   spSPointer(A0),A4
        MOVEA.L   SRsrcTblPtr,A0
        _GetPtrSize
        TST.L     D0
        BGE.S     SUPDATESRT.gotSize
SUPDATESRT.noSpace:
        MOVE.L    #smSRTOvrFlErr,D0
        BRA.W     SUPDATESRT.done
SUPDATESRT.gotSize:
        ADD.L     SRsrcTblPtr,D0                ; the end of the block
        SUBI.L    #srtRecSize,D0                ; the last record of it
        CMP.L     EndSRTPtr,D0
        BLE.S     SUPDATESRT.noSpace            ; the end mark is there: the table is full
        MOVEA.L   EndSRTPtr,A2
        ADDA.W    #srtRecSize,A2                ; A2 = the new place of the end mark, 1 record later
        MOVE.L    A2,D0
        SUB.L     A4,D0                         ; the bytes from A4 to the last byte of the end mark
        MOVEA.L   A4,A0
        MOVEA.L   A0,A1
        ADDA.W    #srtRecSize,A1                ; move all records after it up by 1
        _BlockMove
        MOVE.L    A2,EndSRTPtr
        MOVEA.L   A3,A0
        MOVEA.L   spSPointer(A0),A2             ; A2 = the free record
        MOVE.B    spSlot(A0),srtSlot(A2)
        MOVE.B    spId(A0),srtId(A2)
        MOVE.B    spExtDev(A0),srtExtDev(A2)
        CLR.B     (A2)                          ; srtHWDev
        CLR.L     srtCategory(A2)
        CLR.L     srtDrvrSW(A2)
        CLR.L     srtSRsrcPtr(A2)
        MOVEQ     #sFindSRsrcPtr,D0
        _SlotManager
        BNE.S     SUPDATESRT.setRefNum          ; the card has no such sResource: the record stays without a type
        MOVE.L    spSPointer(A0),srtSRsrcPtr(A2)
        MOVE.B    #sRsrcType,spId(A0)
        MOVEQ     #sFindStruct,D0
        _SlotManager
        BNE.S     SUPDATESRT.setRefNum
        MOVE.L    #8,spSize(A0)                 ; the type has 4 words
        MOVE.L    A5,(A0)
        MOVEQ     #sReadStruct,D0
        _SlotManager
        BNE.S     SUPDATESRT.setRefNum
        MOVE.L    (A5),srtCategory(A2)
        MOVE.L    4(A5),srtDrvrSW(A2)
        MOVE.L    srtSRsrcPtr(A2),spSPointer(A0)
        MOVE.B    #sRsrcHWDevId,spId(A0)
        MOVEQ     #sReadByte,D0
        _SlotManager
        BNE.S     SUPDATESRT.setRefNum
        MOVE.B    spResult+3(A0),(A2)           ; srtHWDev
SUPDATESRT.setRefNum:
        MOVE.W    spRefNum(A0),srtRefNum(A2)
        MOVE.W    spIOReserved(A0),srtIOReserved(A2)
        MOVEQ     #0,D0
SUPDATESRT.done:
        MOVEA.L   A3,A0
        MOVE.B    (SP)+,spId(A0)
        ADDQ.W    #8,SP
        MOVEM.L   (SP)+,A2-A5
        RTS
