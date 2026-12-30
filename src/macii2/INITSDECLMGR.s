; INITSDECLMGR.s
; The call sInitSDeclMgr: makes the data of the Slot Manager
; $0041DC-$0044B4
;
; The start of SREADBYTE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; INITSDECLMGR                                                                              $0041DC
;
; The call sInitSDeclMgr. It makes a record for each slot, and looks for a card there. If a card has
; a good declaration ROM, the record gets the address of its list of sResources. Else it gets an
; error.
;
; SInfoPtr points to a block of $80 bytes:
;
;    $00  the bus error vector of the system, while the Slot Manager reads a card
;    $04  smBusErrProc: the address of SBUSERRPROC
;    $08  smBusErrExit: the place to continue after the last failed read
;    $0C  not used here
;    $10  7 records (SInfoRecord) of 16 bytes: slots $9 to $E, and one that the loop does not use
;
; In:    A0           the parameter block (SpBlock). Its fields need no values
; Out:   D0           0, or smNosInfoArray = no memory
;        SInfoPtr     the block, or -1
;        MMU32bit     1: 32-bit addresses, if D0 is 0. SLOTMANAGER sets the old mode again
; Uses:  D0-D2
; Apple: OS/SlotMgr/SlotMgrInit.a:491-772 (AllocSlot, InitsInfo and VerifySlot), in different code
; Doc:   Inside Macintosh V-452
;---------------------------------------------------------------------------------------------------
INITSDECLMGR:
        BRA.W     InitSInfoArray

;---------------------------------------------------------------------------------------------------
; CkByteLane                                                                                $0041E0
;
; Reads the ByteLanes value of a declaration ROM at one address, and tests it. The low 4 bits have a
; 1 for each byte lane that the ROM uses. The high 4 bits are the opposite, as a test: $E1 = only
; lane 0.
;
; In:    A5           the address, $FsFFFFFC to $FsFFFFFF
;        D2.L         the byte lane of this address, 0 to 3
;        A3           the sInfo record of the slot
;        A2           the record at SInfoPtr
; Out:   D0.W         0, smBLFieldBad = not a good value, or smEmptySlot = bus error. The
;                     condition codes agree with it
;        siCPUByteLanes, siTopOfROM   if D0 is 0: the 4 bits, and the low byte of A5
; Uses:  D0, D1, D7, A1
; Name:  ours. GetByteLane of Apple (SlotMgrInit.a:795) has other code
; Apple: OS/SlotMgr/SlotMgrInit.a:776-828 (GetByteLane), in different code
;---------------------------------------------------------------------------------------------------
CkByteLane:
        MOVEM.L   D5-D6,-(SP)
        MOVEQ     #0,D5
        MOVE.W    siTOConst(A3),D7              ; how many times to try
        LEA       CkByteLaneBusErr(PC),A1
        MOVE.L    A1,smBusErrExit(A2)
        MOVE.L    BusErrVct,(A2)                ; save the vector of the system
        MOVE.L    smBusErrProc(A2),BusErrVct
        MOVE.B    (A5),D5                       ; a read of the card
        MOVE.L    (A2),BusErrVct                ; the vector of the system again
        MOVE.L    D5,D1
        NOT.B     D1
        ANDI.B    #$F,D1
        LSR.B     #4,D5                         ; the high 4 bits
        CMP.B     D5,D1
        BNE.S     CkByteLane.bad                ; not the opposite of the low 4 bits
        NOT.B     D5
        ANDI.L    #$F,D5                        ; the low 4 bits again
        BEQ.S     CkByteLane.bad                ; no byte lanes
        BTST      D2,D5
        BEQ.S     CkByteLane.bad                ; the ROM does not use the lane of this address
        MOVE.B    D5,siCPUByteLanes(A3)
        MOVE.W    A5,D1
        MOVE.B    D1,siTopOfROM(A3)
        MOVEQ     #0,D0
        BRA.S     CkByteLaneExit
CkByteLane.bad:
        MOVE.W    #smBLFieldBad,D0
        BRA.S     CkByteLaneExit

;---------------------------------------------------------------------------------------------------
; CkByteLaneBusErr                                                                          $004232
;
; CkByteLane continues here after a bus error. The entry CkByteLaneExit is its normal end.
;
; In:    A2           the record at SInfoPtr
; Out:   D0.W         smEmptySlot
; Uses:  D0. D5 and D6 get their values at the entry of CkByteLane again
; Name:  ours
;---------------------------------------------------------------------------------------------------
CkByteLaneBusErr:
        MOVE.L    (A2),BusErrVct
        MOVE.L    #smEmptySlot,D0
CkByteLaneExit:
        MOVEM.L   (SP)+,D5-D6
        TST.W     D0
        RTS

;---------------------------------------------------------------------------------------------------
; CkFormatBlock                                                                             $004244
;
; Tests the fields of a format block. The test of the test pattern is not here: the caller did it.
;
; In:    A4           a copy of the format block
; Out:   D0.W         0, or the error: smFormatErr, smRevisionErr, smNoDir (no list), or smResrvErr
;                     (a field is not 0). The condition codes agree with it
; Uses:  D0, D1
; Name:  ours. VerifyFormat of Apple (SlotMgrInit.a:842) has other code
; Apple: OS/SlotMgr/SlotMgrInit.a:830-869 (VerifyFormat), in different code
; Doc:   Inside Macintosh V-450
;---------------------------------------------------------------------------------------------------
CkFormatBlock:
        CMPI.B    #appleFormat,fhFormat(A4)
        BEQ.S     CkFormatBlock.formatOK
        MOVE.W    #smFormatErr,D0
        BRA.S     CkFormatBlock.done
CkFormatBlock.formatOK:
        CMPI.B    #romRevRange,fhROMRev(A4)
        BLS.S     CkFormatBlock.revisionOK
        MOVE.W    #smRevisionErr,D0
        BRA.S     CkFormatBlock.done
CkFormatBlock.revisionOK:
        TST.B     fhReserved(A4)
        BEQ.S     CkFormatBlock.reservedOK
        MOVE.W    #smResrvErr,D0
        BRA.S     CkFormatBlock.done
CkFormatBlock.reservedOK:
        MOVE.L    (A4),D1                       ; fhDirOffset
        AND.L     Lo3Bytes,D1
        BNE.S     CkFormatBlock.hasDir
        MOVE.W    #smNoDir,D0
        BRA.S     CkFormatBlock.done
CkFormatBlock.hasDir:
        MOVE.L    (A4),D1                       ; the high byte of fhDirOffset must be 0
        ANDI.L    #$FF000000,D1
        BEQ.S     CkFormatBlock.good
        MOVE.W    #smResrvErr,D0
        BRA.S     CkFormatBlock.done
CkFormatBlock.good:
        MOVEQ     #0,D0
CkFormatBlock.done:
        RTS

;---------------------------------------------------------------------------------------------------
; CkDeclCRC                                                                                 $00428E
;
; Calculates the checksum of a declaration ROM, and compares it with fhCRC. For each byte, the sum
; rotates to the left by 1 bit, and then the routine adds the byte. The 4 bytes of fhCRC itself
; count as 0.
;
; In:    A3           the sInfo record of the slot
;        A4           a copy of the format block
;        A5           an address in the slot
;        A2           the record at SInfoPtr
;        A0           the parameter block (SpBlock)
; Out:   D0.W         0, or smCRCFail. After a bus error: smUnExBusErr. The condition codes agree
;                     with it
; Uses:  D0, D1, D7, A1
; Name:  ours. VerifyCRC of Apple (SlotMgrInit.a:895) has other code
; Apple: OS/SlotMgr/SlotMgrInit.a:871-957 (VerifyCRC), in different code
; Doc:   Designing Cards and Drivers, page 8-7
;---------------------------------------------------------------------------------------------------
CkDeclCRC:
        LINK.W    A6,#-8
        MOVEM.L   D3-D6/A6,-(SP)
        MOVE.L    A5,-(SP)
        MOVE.W    siTOConst(A3),D3              ; D3 = how many times to try a read
        ; A5 = $FsFFFFxx, the last byte of the ROM.
        MOVE.L    A5,D1
        ORI.L     #$FFFFFF,D1
        MOVE.B    siTopOfROM(A3),D1
        MOVEA.L   D1,A5
        ; The addresses of the first and the last byte of fhCRC, which is 11 to 8 bytes before the
        ; end.
        MOVEQ     #$B,D1
        NEG.L     D1
        MOVE.L    A5,spSPointer(A0)
        MOVE.L    D1,spOffsetData(A0)
        MOVE.B    siCPUByteLanes(A3),spByteLanes(A0)
        MOVEQ     #sCalcSPointer,D0
        _SlotManager
        BNE.W     CkDeclCRC.bad
        MOVE.L    spSPointer(A0),crcFirst(A6)
        MOVE.L    #3,spOffsetData(A0)
        MOVEQ     #sCalcSPointer,D0
        _SlotManager
        BNE.W     CkDeclCRC.bad
        MOVE.L    spSPointer(A0),crcLast(A6)
        ; A5 = the first byte of the ROM.
        MOVE.L    fhLength(A4),D4               ; D4 = how many bytes
        MOVE.L    D4,D1
        NEG.L     D1
        ADDQ.L    #1,D1
        MOVE.L    A5,spSPointer(A0)
        MOVE.L    D1,spOffsetData(A0)
        MOVEQ     #sCalcSPointer,D0
        _SlotManager
        BNE.S     CkDeclCRC.bad
        MOVEA.L   spSPointer(A0),A5
        MOVE.B    siCPUByteLanes(A3),spByteLanes(A0)
        BSET      #fConsecBytes,spFlags(A0)
        MOVEQ     #sCalcStep,D0
        _SlotManager
        BNE.S     CkDeclCRC.bad
        MOVE.L    (A0),D5                       ; D5 = the step register
        MOVEQ     #0,D6                         ; D6 = the sum
        MOVEQ     #0,D1
        ; From here a bus error goes to SBUSERRPROC. After the last try it continues at
        ; CkDeclCRCBusErr.
        LEA       CkDeclCRCBusErr(PC),A1
        MOVE.L    A1,smBusErrExit(A2)
        MOVE.L    BusErrVct,(A2)
        MOVE.L    smBusErrProc(A2),BusErrVct
CkDeclCRC.Loop:
        ROL.L     #1,D6
        CMPA.L    crcFirst(A6),A5
        BCS.S     CkDeclCRC.Continue
        CMPA.L    crcLast(A6),A5
        BLS.S     CkDeclCRC.EndLoop             ; a byte of fhCRC: only the rotation
CkDeclCRC.Continue:
        MOVE.W    D3,D7                         ; the tries for this byte
        MOVE.B    (A5),D1                       ; a read of the card
        ADD.L     D1,D6
CkDeclCRC.EndLoop:
        MOVE.B    D5,D1                         ; the distance to the next byte
        ADDA.W    D1,A5
CkDeclCRC.nextStep:
        ROR.L     #8,D5
        TST.B     D5
        BEQ.S     CkDeclCRC.nextStep            ; 0: unused part of the register
        SUBQ.L    #1,D4
        BNE.S     CkDeclCRC.Loop
        MOVE.L    (A2),BusErrVct                ; the vector of the system again
        MOVEQ     #0,D0
        CMP.L     fhCRC(A4),D6
        BEQ.S     CkDeclCRCExit
CkDeclCRC.bad:
        MOVE.W    #smCRCFail,D0
        BRA.S     CkDeclCRCExit

;---------------------------------------------------------------------------------------------------
; CkDeclCRCBusErr                                                                           $00435A
;
; CkDeclCRC continues here when all tries of a read failed. The entry CkDeclCRCExit is its normal
; end. The code of INITSDECLMGR starts after it, at InitSInfoArray.
;
; In:    A2           the record at SInfoPtr
;        D0           smUnExBusErr, from SBUSERRPROC
; Out:   as CkDeclCRC
; Uses:  D3-D6, A5, A6 get their values at the entry of CkDeclCRC again
; Name:  ours
;---------------------------------------------------------------------------------------------------
CkDeclCRCBusErr:
        MOVE.L    (A2),BusErrVct                ; the vector of the system again
CkDeclCRCExit:
        MOVEA.L   (SP)+,A5
        MOVEM.L   (SP)+,D3-D6/A6
        UNLK      A6
        TST.W     D0
        RTS
InitSInfoArray:
        ; The code of INITSDECLMGR. The copy of a format block is on the stack, at A4.
        MOVEM.L   D3/D7-A5,-(SP)
        SUBA.W    #$14,SP
        MOVEA.L   SP,A4
        MOVEA.L   A0,A1
        MOVE.L    SInfoPtr,D1
        BLE.S     CkDeclCRCBusErr.newBlock      ; no block from an earlier call
        MOVEA.L   D1,A0
        _DisposPtr
CkDeclCRCBusErr.newBlock:
        MOVE.L    #$80,D0
        _NewPtrSysClear
        BEQ.W     CkDeclCRCBusErr.gotBlock
        MOVE.W    #smNosInfoArray,D0
        MOVE.L    MinusOne,SInfoPtr
        BRA.W     InitSInfoDone
CkDeclCRCBusErr.gotBlock:
        JSR       JSlotSetSInfo.L               ; A3 and SInfoPtr = the block, and 32-bit addresses
        MOVEA.L   A1,A0
        MOVEA.L   A3,A2
        LEA       SBUSERRPROC(PC),A1
        MOVE.L    A1,smBusErrProc(A2)
        ; The record of each slot gets the usual number of tries.
        MOVEQ     #sFirstSlot,D3
        ADDA.W    #$10,A3                       ; after the first 16 bytes
CkDeclCRCBusErr.setTries:
        MOVE.W    #defaultTO,siTOConst(A3)
        ADDQ.W    #1,D3
        ADDA.W    #$10,A3                       ; the size of an sInfo record
        CMPI.W    #sLastSlot,D3
        BLE.S     CkDeclCRCBusErr.setTries
        ; A loop for all slots: D3 = the slot, A3 = its record, A5 = an address in it.
        MOVEA.L   SInfoPtr,A3
        MOVEQ     #sFirstSlot,D3
        MOVEA.L   #-$6000001,A5                 ; $F9FFFFFF
        ADDA.W    #$10,A3
CkSlot:
        ; A slot without a card gives a bus error.
        MOVE.L    A5,D1
        ORI.L     #$FFFFFF,D1
        MOVEA.L   D1,A5                         ; the last byte of the slot, $FsFFFFFF
        MOVE.W    siTOConst(A3),D7              ; how many times to try
        LEA       CkSlotBusErr(PC),A1
        MOVE.L    A1,smBusErrExit(A2)
        MOVE.L    BusErrVct,(A2)
        MOVE.L    smBusErrProc(A2),BusErrVct
        MOVE.B    (A5),D1                       ; a read of the card. Its value has no use
        MOVE.L    (A2),BusErrVct                ; the vector of the system again
        ; Look for the ByteLanes value in the last 4 bytes, one for each byte lane. The test pattern
        ; of the format block shows that it is the correct place.
        MOVEQ     #3,D2                         ; D2 = the byte lane
CkDeclCRCBusErr.Loop:
        BSR.W     CkByteLane
        BEQ.S     CkDeclCRCBusErr.readFormat
        CMPI.W    #smEmptySlot,D0
        BNE.S     CkDeclCRCBusErr.EndLoop
        MOVE.W    D0,siInitStatusA(A3)
        BRA.W     CkSlotNext
CkDeclCRCBusErr.readFormat:
        MOVE.B    D3,spSlot(A0)
        MOVE.L    A4,(A0)                       ; the buffer
        MOVEQ     #sReadFHeader,D0
        _SlotManager
        BNE.S     CkDeclCRCBusErr.EndLoop
        CMPI.L    #testPattern,fhTstPat(A4)
        BEQ.S     CkDeclCRCBusErr.found
CkDeclCRCBusErr.EndLoop:
        SUBQ.L    #1,A5                         ; an incorrect lane: the address before it
        DBF       D2,CkDeclCRCBusErr.Loop
        MOVE.W    #smBLFieldBad,siInitStatusA(A3)
        BRA.W     CkSlotNext
CkDeclCRCBusErr.found:
        BSR.W     CkFormatBlock
        BEQ.S     CkDeclCRCBusErr.formatOK
        MOVE.W    D0,siInitStatusA(A3)
        BRA.W     CkSlotNext
CkDeclCRCBusErr.formatOK:
        BSR.W     CkDeclCRC
        BEQ.S     CkDeclCRCBusErr.GoodRom
        MOVE.W    #smCRCFail,siInitStatusA(A3)
        BRA.W     CkSlotNext
        ; The offset of the directory counts from its own field, the first of the format block.
CkDeclCRCBusErr.GoodRom:
        MOVE.L    #-$13,spOffsetData(A0)        ; from the last byte of the ROM to the first of the format block
        MOVE.L    A5,spSPointer(A0)
        MOVE.B    siCPUByteLanes(A3),spByteLanes(A0)
        MOVEQ     #sCalcSPointer,D0
        _SlotManager
        BNE.S     CkDeclCRCBusErr.noDir
        MOVE.L    (A4),spOffsetData(A0)         ; fhDirOffset
        MOVEQ     #sCalcSPointer,D0
        _SlotManager
        BNE.S     CkDeclCRCBusErr.noDir
        MOVE.L    spSPointer(A0),(A3)           ; siDirPtr = the list of all sResources of the card
        BRA.S     CkSlotNext
CkDeclCRCBusErr.noDir:
        MOVE.W    #smNoDir,siInitStatusA(A3)
        BRA.S     CkSlotNext

;---------------------------------------------------------------------------------------------------
; CkSlotBusErr                                                                              $004484
;
; INITSDECLMGR continues here if the first read of a slot gives only bus errors: the slot is empty.
; The entry CkSlotNext is the end of its loop, and InitSInfoDone is its end.
;
; In:    A2           the record at SInfoPtr
;        A3           the sInfo record of the slot
; Out:   as INITSDECLMGR
; Uses:  D0-D2. D3, D7 and A0-A5 get their values at the entry of INITSDECLMGR again
; Name:  ours
;---------------------------------------------------------------------------------------------------
CkSlotBusErr:
        MOVE.L    (A2),BusErrVct                ; the vector of the system again
        MOVE.W    #smEmptySlot,siInitStatusA(A3)
CkSlotNext:
        MOVE.B    #stateSDMInit,siState(A3)     ; also for a slot with an error
        ADDQ.W    #1,D3
        ADDA.L    #minorStep,A5
        ADDA.W    #$10,A3
        CMPI.W    #sLastSlot,D3
        BLE.W     CkSlot
        MOVEQ     #0,D0
InitSInfoDone:
        ADDA.W    #$14,SP
        MOVEM.L   (SP)+,D3/D7-A5
        RTS
