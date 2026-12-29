; SREADSTRUCT.s
; Copies a number of bytes from the declaration ROM to RAM
; $003CFA-$003D92
;
; The start of SREADBYTE.s also tells about this file.
;
; FAULTS. SREADSTRUCT has a fault.

;---------------------------------------------------------------------------------------------------
; SREADSTRUCT                                                                               $003CFA
;
; Copies a number of bytes from the declaration ROM to RAM.
;
; In:    A0           the parameter block (SpBlock)
;        spSPointer   the first byte in the declaration ROM
;        spSize       how many bytes. Only the low word counts: 0 there is 65536 bytes
;        spResult     where to put them
; Out:   D0           0, or an error
; Uses:  D0-D2, A1
; Apple: OS/SlotMgr/SlotMgr.a:529-606 (ReadSlotStruct), in different code
; Doc:   Inside Macintosh V-446
;---------------------------------------------------------------------------------------------------
SREADSTRUCT:
        MOVEM.L   D3-D4/D7/A2-A6,-(SP)
        MOVE.B    spSlot(A0),-(SP)
        MOVE.L    spSPointer(A0),-(SP)
        MOVEA.L   (A0),A5                       ; A5 = the buffer
        MOVE.L    A5,-(SP)
        MOVEA.L   SInfoPtr,A2                   ; A2 = the record with the bus error vector
        MOVEQ     #sPtrToSlot,D0
        _SlotManager
        BNE.W     SREADSTRUCT.done
        MOVEQ     #sFindSInfoRecPtr,D0
        _SlotManager
        BNE.W     SREADSTRUCT.done
        MOVEA.L   (A0),A4                       ; A4 = the sInfo record of the slot
        TST.W     siInitStatusA(A4)
        BGE.S     SREADSTRUCT.cardOK            ; no error
        ; An error in the code: the long has siInitStatusA in its high word, and siInitStatusV in
        ; its low word. The caller tests only the low word, and does not see the error if
        ; siInitStatusV is 0.
        MOVE.L    siInitStatusA(A4),D0
        BRA.W     SREADSTRUCT.done
SREADSTRUCT.cardOK:
        MOVE.W    siTOConst(A4),D4              ; D4 = how many times to try a read
        JSR       JSlotReadSetup.L              ; A1 = spSPointer, A3 = the buffer without the high byte
        MOVE.L    spSize(A0),D3
        MOVE.B    siCPUByteLanes(A4),spByteLanes(A0)
        BSET      #fConsecBytes,spFlags(A0)
        MOVEQ     #sCalcStep,D0
        _SlotManager
        BNE.S     SREADSTRUCT.done
        MOVE.L    (A0),D1                       ; D1 = the step register
        MOVEQ     #0,D2
        ; From here a bus error goes to SBUSERRPROC. After the last try it continues at .busErr.
        LEA       SREADSTRUCT.busErr(PC),A6
        MOVE.L    A6,smBusErrExit(A2)
        MOVE.L    BusErrVct,(A2)                ; save the vector of the system
        MOVE.L    smBusErrProc(A2),BusErrVct
SREADSTRUCT.nextByte:
        MOVE.W    D4,D7                         ; the tries for this byte
        MOVE.B    (A1),(A3)+                    ; a read of the card
        MOVE.B    D1,D2                         ; the distance to the next byte
        ADDA.W    D2,A1
SREADSTRUCT.nextStep:
        ROR.L     #8,D1                         ; the next distance
        TST.B     D1
        BEQ.S     SREADSTRUCT.nextStep          ; 0: unused part of the register
        SUBQ.W    #1,D3
        BNE.S     SREADSTRUCT.nextByte
        MOVE.L    (A2),BusErrVct                ; the vector of the system again
        MOVEQ     #noErr,D0
        BRA.S     SREADSTRUCT.done
SREADSTRUCT.busErr:
        MOVE.L    (A2),BusErrVct                ; D0 = smUnExBusErr
SREADSTRUCT.done:
        MOVE.L    (SP)+,(A0)                    ; the buffer again: sFindSInfoRecPtr and sCalcStep used spResult
        MOVE.L    (SP)+,spSPointer(A0)
        MOVE.B    (SP)+,spSlot(A0)
        MOVEM.L   (SP)+,D3-D4/D7/A2-A6
        RTS
