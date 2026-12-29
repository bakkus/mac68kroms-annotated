; INITSRSRCTABLE.s
; Makes the Slot Resource Table, with one record for each sResource of each good card
; $0048D6-$004A78
;
; The start of SREADBYTE.s also tells about this file.
;
; FAULTS. NextDirEntry has faults.

;---------------------------------------------------------------------------------------------------
; INITSRSRCTABLE                                                                            $0048D6
;
; Makes the Slot Resource Table in the system heap, with one record for each sResource of each good
; card. A record has 20 bytes:
;
;    0   srtHWDev      ID of the hardware device
;    1   srtSlot       slot
;    2   srtId         ID of the sResource. Slot and ID are $FF in the record after the last
;    3   srtExtDev     external device, 0 here. A driver can have more than one of them
;    4   srtRefNum     reference number of the driver, 0 = not open
;    6   srtIOReserved
;    8   srtCategory   type: 4 words, category, type, driver software and driver hardware
;    $10 srtSRsrcPtr   address of the sResource list in the declaration ROM
;
; The records are in the order of bytes 1 to 3. There is space for 29 more records, because
; SUPDATESRT can add some.
;
; In:    A0           the parameter block (SpBlock). Its fields need no values
; Out:   D0           0, or smInitTblVErr = no memory
;        SRsrcTblPtr  the table
;        EndSRTPtr    the record after the last
; Uses:  D0-D2, A1
; Doc:   Inside Macintosh V-454
;---------------------------------------------------------------------------------------------------
INITSRSRCTABLE:
        BRA.W     InitSRTBody

;---------------------------------------------------------------------------------------------------
; NextDirEntry                                                                              $0048DA
;
; Finds the next sResource in the directories of the cards. It starts after a given ID in a given
; slot, and goes to the next slots if necessary. A slot without a good card and a directory with
; IDs in the wrong order are no error: the routine goes to the next slot.
;
; An error in the code: a bus error must also go to the next slot, but it does not. SBUSERRPROC
; takes the address to continue from the record at A2, and here A3 has that record. A2 has the list
; of the sResource before this one, or first the address of SLOTMANAGER. If all tries give an error,
; the RTE goes to an incorrect address.
;
; In:    A0           the parameter block (SpBlock)
;        spSlot, spId the sResource before it. All 0 = start
;        A3           the record at SInfoPtr
; Out:   D0.L         0, or smNoMoresRsrcs. The condition codes agree with it
;        spSlot, spId the sResource
;        A2           its list in the declaration ROM
; Uses:  D0, D1, A1, A2
; Name:  ours
;---------------------------------------------------------------------------------------------------
NextDirEntry:
        MOVEM.L   D2-D7/A4-A5,-(SP)
        MOVE.L    spSPointer(A0),-(SP)
NextDirTry:
        CMPI.B    #sLastSlot,spSlot(A0)
        BHI.W     NextDirExit
        MOVEQ     #sFindSInfoRecPtr,D0
        _SlotManager
        BNE.W     NextDirSlot
        MOVEA.L   (A0),A4                       ; A4 = the sInfo record
        TST.W     siInitStatusA(A4)
        BNE.W     NextDirSlot
        MOVEA.L   (A4),A5                       ; siDirPtr: the directory of the card
        MOVE.W    siTOConst(A4),D6              ; D6 = how many times to try a read
        MOVE.L    A5,spSPointer(A0)
        MOVE.B    siCPUByteLanes(A4),spByteLanes(A0)
        BCLR      #fConsecBytes,spFlags(A0)     ; steps from ID to ID
        MOVEQ     #sCalcStep,D0
        _SlotManager
        BNE.W     NextDirSlot
        MOVE.L    (A0),D3                       ; D3 = the step register
        MOVEQ     #0,D1
        MOVE.W    D6,D7
        LEA       NextDirBusErr(PC),A1          ; must be the place after the last failed read, see above
        MOVE.L    A1,smBusErrExit(A3)
        MOVE.L    BusErrVct,(A3)
        MOVE.L    smBusErrProc(A3),BusErrVct
        MOVE.B    (A5),D1                       ; the first ID
        CMP.B     spId(A0),D1
        BHI.S     NextDirEntry.found            ; it is after the given ID
        BRA.S     NextDirEntry.step
NextDirEntry.nextId:
        MOVE.W    D6,D7
        MOVE.B    (A5),D1                       ; a read of the card
        CMP.B     spId(A0),D1
        BHI.S     NextDirEntry.found
        CMP.B     D5,D1                         ; D5 = the ID before it
        BLS.S     NextDirSlot                   ; the IDs do not go up. An error: the next read saves SBUSERRPROC as the vector of the system
NextDirEntry.step:
        MOVE.B    D1,D5
        MOVE.B    D3,D1                         ; the distance to the next ID
        ADDA.W    D1,A5
NextDirEntry.nextStep:
        ROR.L     #8,D3
        TST.B     D3
        BEQ.S     NextDirEntry.nextStep
        BRA.S     NextDirEntry.nextId
NextDirEntry.found:
        MOVE.L    (A3),BusErrVct                ; the vector of the system again
        CMPI.B    #endOfList,D1
        BEQ.S     NextDirSlot
        MOVE.B    D1,spId(A0)
        MOVE.L    (A4),spSPointer(A0)           ; the directory
        MOVEQ     #sFindStruct,D0
        _SlotManager
        BNE.S     NextDirSlot
        MOVEA.L   spSPointer(A0),A2
        MOVEQ     #0,D0
        BRA.S     NextDirExit

;---------------------------------------------------------------------------------------------------
; NextDirBusErr                                                                             $00497A
;
; NextDirEntry must continue here when all tries of a read failed. The code does not get here,
; because SBUSERRPROC uses A2 and not A3: see NextDirEntry. The entry NextDirSlot goes to the next
; slot, and NextDirExit is the end. The code of INITSRSRCTABLE starts after it, at InitSRTBody.
;
; In:    A3           the record at SInfoPtr
; Out:   as NextDirEntry
; Uses:  D0, D1, A1, A2. D2-D7, A4 and A5 get their values at the entry of NextDirEntry again
; Name:  ours
;---------------------------------------------------------------------------------------------------
NextDirBusErr:
        MOVE.L    (A3),BusErrVct                ; the vector of the system again
NextDirSlot:
        ADDQ.B    #1,spSlot(A0)
        CLR.B     spId(A0)                      ; its first sResource
        BRA.W     NextDirTry
NextDirExit:
        CMPI.B    #sLastSlot,spSlot(A0)
        BLS.S     NextDirBusErr.found
        MOVE.L    #smNoMoresRsrcs,D0
NextDirBusErr.found:
        MOVE.L    (SP)+,spSPointer(A0)
        MOVEM.L   (SP)+,D2-D7/A4-A5
        TST.L     D0
        RTS
InitSRTBody:
        MOVEM.L   A0/A2-A5,-(SP)
        SUBQ.W    #8,SP                         ; A5 = 8 bytes for a type
        MOVEA.L   SP,A5
        MOVEA.L   SInfoPtr,A3
        ; Step 1: count the sResources, in D2.
        MOVEQ     #0,D2
        CLR.B     spSlot(A0)                    ; the first slots have no record: NextDirEntry goes over them
        CLR.B     spId(A0)
NextDirBusErr.count:
        BSR.W     NextDirEntry
        BNE.S     NextDirBusErr.counted
        ADDQ.W    #1,D2
        BRA.S     NextDirBusErr.count
        ; Step 2: make the table. This part of the code is at the end of the ROM, because it changes
        ;         the address mode.
NextDirBusErr.counted:
        MOVEA.L   A0,A1                         ; A1 = the parameter block
        MOVE.L    SRsrcTblPtr,D1                ; the table of an earlier call, or 0
        JMP       JSlotNewSRT.L
        DCB.W     6,0                           ; no code: version 1 of this ROM had step 2 here
InitSRTFill:
        ; Step 3: fill the table. D2 counts down, and keeps the last record free for the end mark.
        BNE.S     NextDirBusErr.noMemory        ; D0 = the result of _NewPtr
        MOVE.L    A0,SRsrcTblPtr
        MOVEA.L   A1,A0
        MOVEA.L   SRsrcTblPtr,A4                ; A4 = the record
        SUBQ.L    #1,D2
        CLR.B     spSlot(A0)
        CLR.B     spId(A0)
NextDirBusErr.nextRecord:
        BSR.W     NextDirEntry
        BNE.S     NextDirBusErr.end             ; no more sResources
        MOVE.B    spSlot(A0),srtSlot(A4)
        MOVE.B    spId(A0),srtId(A4)
        MOVE.L    A2,srtSRsrcPtr(A4)
        MOVE.L    A2,spSPointer(A0)
        MOVE.B    #sRsrcType,spId(A0)
        MOVEQ     #sFindStruct,D0
        _SlotManager
        BNE.S     NextDirBusErr.recordDone
        MOVE.L    #8,spSize(A0)                 ; the type has 4 words
        MOVE.L    A5,(A0)
        MOVEQ     #sReadStruct,D0
        _SlotManager
        BNE.S     NextDirBusErr.recordDone
        MOVE.L    (A5),srtCategory(A4)
        MOVE.L    4(A5),srtDrvrSW(A4)
        MOVE.L    A2,spSPointer(A0)
        MOVE.B    #sRsrcHWDevId,spId(A0)
        MOVEQ     #sReadByte,D0
        _SlotManager
        BNE.S     NextDirBusErr.recordDone
        MOVE.B    spResult+3(A0),(A4)           ; srtHWDev
NextDirBusErr.recordDone:
        MOVE.B    srtId(A4),spId(A0)
        ADDA.W    #srtRecSize,A4
        SUBQ.L    #1,D2
        BEQ.S     NextDirBusErr.end
        BRA.S     NextDirBusErr.nextRecord
NextDirBusErr.noMemory:
        MOVE.L    #smInitTblVErr,D0
        BRA.S     NextDirBusErr.done
NextDirBusErr.end:
        MOVE.L    A4,EndSRTPtr                  ; the end mark
        MOVE.B    #$FF,srtSlot(A4)
        MOVE.B    #$FF,srtId(A4)
        MOVEQ     #0,D0
NextDirBusErr.done:
        ADDQ.W    #8,SP
        MOVEM.L   (SP)+,A0/A2-A5
        RTS
