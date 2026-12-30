; SOFFSETDATA.s
; Finds an entry in an sResource list, and reads it
; $0045E6-$004708
;
; The start of SREADBYTE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SOFFSETDATA                                                                               $0045E6
;
; Finds an entry in an sResource list, and reads it. An entry has 4 bytes: its ID, and 24 bits that
; are an offset or a small value. The IDs of a list go up, and $FF ends it.
;
; In:    A0           the parameter block (SpBlock)
;        spSPointer   the list
;        spId         the ID of the entry
; Out:   D0           0, or an error: smBadRefId = not in the list, smBadsList = the IDs do not go
;                     up, smUnExBusErr = all tries of a read failed, an error of sPtrToSlot, or the
;                     error of the slot
;        spOffsetData the 24 bits, with 0 in the high byte
;        spSPointer   the entry
;        spByteLanes  the byte lanes of the card
; Uses:  D0-D2, A1
; Apple: OS/SlotMgr/SlotMgr.a:3142-3218 (OffsetData), in different code
; Doc:   Inside Macintosh V-453; Designing Cards and Drivers, page 8-10
;---------------------------------------------------------------------------------------------------
SOFFSETDATA:
        MOVEM.L   D3-D7/A2-A6,-(SP)
        MOVE.B    spSlot(A0),-(SP)
        MOVEA.L   SInfoPtr,A2                   ; A2 = the record with the bus error vector
        MOVEA.L   spSPointer(A0),A1
        MOVE.B    spId(A0),D2
        CLR.L     spOffsetData(A0)
        CMPI.B    #endOfList,D2
        BNE.S     SOFFSETDATA.goodId
        MOVE.L    #smBadRefId,D0
        BRA.W     SOFFSETDATA.Done
SOFFSETDATA.goodId:
        MOVEQ     #sPtrToSlot,D0
        _SlotManager
        BNE.W     SOFFSETDATA.Done
        MOVEQ     #sFindSInfoRecPtr,D0
        _SlotManager
        BNE.W     SOFFSETDATA.Done
        MOVEA.L   (A0),A3                       ; A3 = the sInfo record
        TST.W     siInitStatusA(A3)
        BEQ.S     SOFFSETDATA.cardOK
        MOVE.W    siInitStatusA(A3),D0          ; the error of the slot
        EXT.L     D0
        BRA.W     SOFFSETDATA.Done
SOFFSETDATA.cardOK:
        MOVEA.W   siTOConst(A3),A5              ; A5 = how many times to try a read
        MOVE.L    A1,spSPointer(A0)
        MOVE.B    siCPUByteLanes(A3),spByteLanes(A0)
        ; Step 1: find the ID. The step register gives the distance from one ID to the next: 4 bytes
        ;         of the ROM.
        BCLR      #fConsecBytes,spFlags(A0)
        MOVEQ     #sCalcStep,D0
        _SlotManager
        BNE.W     SOFFSETDATA.Done
        MOVE.L    (A0),D4                       ; D4 = the step register
        MOVEQ     #0,D1
        MOVE.W    A5,D7
        LEA       SOFFSETDATA.busErr(PC),A6     ; to continue after the last failed read
        MOVE.L    A6,smBusErrExit(A2)
        MOVE.L    BusErrVct,(A2)
        MOVE.L    smBusErrProc(A2),BusErrVct
        MOVE.B    (A1),D1                       ; the first ID
        CMP.B     D2,D1
        BCC.S     SOFFSETDATA.stop              ; this ID, or a higher one: the search ends
        BRA.S     SOFFSETDATA.step
SOFFSETDATA.nextId:
        MOVE.W    A5,D7
        MOVE.B    (A1),D1                       ; a read of the card
        CMP.B     D2,D1
        BCC.S     SOFFSETDATA.stop
        CMP.B     D3,D1                         ; D3 = the ID before it
        BLS.S     SOFFSETDATA.badList           ; the IDs do not go up
SOFFSETDATA.step:
        MOVE.B    D1,D3
        MOVE.B    D4,D1                         ; the distance to the next ID
        ADDA.W    D1,A1
SOFFSETDATA.nextStep:
        ROR.L     #8,D4
        TST.B     D4
        BEQ.S     SOFFSETDATA.nextStep          ; 0: unused part of the register
        BRA.S     SOFFSETDATA.nextId
SOFFSETDATA.stop:
        MOVE.L    (A2),BusErrVct                ; the vector of the system again
        CMP.B     D2,D1
        BEQ.S     SOFFSETDATA.found             ; found
        MOVE.L    #smBadRefId,D0                ; a higher ID: it is not in the list
        BRA.W     SOFFSETDATA.Done
SOFFSETDATA.badList:
        MOVE.L    (A2),BusErrVct
        MOVE.L    #smBadsList,D0
        BRA.S     SOFFSETDATA.Done
        ; Step 2: read the 3 bytes after the ID. They are consecutive bytes, thus a new step
        ;         register is necessary.
SOFFSETDATA.found:
        MOVEA.L   A1,A4                         ; A4 = the entry
        MOVEQ     #0,D6
        MOVEQ     #2,D5                         ; 3 bytes
        MOVE.L    A1,spSPointer(A0)
        MOVE.B    siCPUByteLanes(A3),spByteLanes(A0)
        BSET      #fConsecBytes,spFlags(A0)
        MOVEQ     #sCalcStep,D0
        _SlotManager
        BNE.S     SOFFSETDATA.Done
        MOVE.L    (A0),D4
        MOVEQ     #0,D1
        LEA       SOFFSETDATA.busErr(PC),A6
        MOVE.L    A6,smBusErrExit(A2)
        MOVE.L    BusErrVct,(A2)
        MOVE.L    smBusErrProc(A2),BusErrVct
SOFFSETDATA.nextByte:
        MOVE.B    D4,D1
        ADDA.W    D1,A1
SOFFSETDATA.nextStep2:
        ROR.L     #8,D4
        TST.B     D4
        BEQ.S     SOFFSETDATA.nextStep2
        LSL.L     #8,D6
        MOVE.W    A5,D7
        MOVE.B    (A1),D6                       ; a read of the card
        DBF       D5,SOFFSETDATA.nextByte
        MOVE.L    (A2),BusErrVct                ; the vector of the system again
        MOVE.L    D6,spOffsetData(A0)
        MOVE.L    A4,spSPointer(A0)
        MOVEQ     #0,D0
        BRA.S     SOFFSETDATA.Done
SOFFSETDATA.busErr:
        MOVE.L    (A2),BusErrVct                ; D0 = smUnExBusErr
SOFFSETDATA.Done:
        MOVE.B    (SP)+,spSlot(A0)
        MOVEM.L   (SP)+,D3-D7/A2-A6
        RTS
