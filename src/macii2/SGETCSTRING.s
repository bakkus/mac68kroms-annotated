; SGETCSTRING.s
; Copies a string from the declaration ROM to a new block in RAM
; $003C00-$003CA4
;
; The start of SREADBYTE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SGETCSTRING                                                                               $003C00
;
; Copies a string that ends with 0 from the declaration ROM to a new block in RAM. The routine reads
; the string two times: first to count its bytes, then sReadStruct copies it.
;
; In:    A0           the parameter block (SpBlock)
;        spSPointer   the list
;        spId         the ID of the entry
; Out:   D0           0, or an error
;        spResult     the new block, in the current heap zone. The caller disposes of it
;        spSize       the size of the string, with its 0
; Uses:  D0-D2, A1
; Apple: OS/SlotMgr/SlotMgr.a:370-443 (GetcString), in different code
; Doc:   Inside Macintosh V-445
;---------------------------------------------------------------------------------------------------
SGETCSTRING:
        MOVEM.L   D3-D4/D7/A2-A4,-(SP)
        MOVE.L    spSPointer(A0),-(SP)
        MOVE.B    spSlot(A0),-(SP)
        MOVEQ     #sPtrToSlot,D0                ; the slot of this list
        _SlotManager
        BNE.W     Done_SGETCSTRING
        MOVEQ     #sFindSInfoRecPtr,D0
        _SlotManager
        BNE.W     Done_SGETCSTRING
        MOVEA.L   (A0),A2
        MOVE.W    siTOConst(A2),D4              ; D4 = how many times to try a read
        MOVEA.L   SInfoPtr,A2                   ; A2 = the record with the bus error vector, see INITSDECLMGR
        CLR.L     (A0)
        MOVEQ     #sFindStruct,D0               ; the address of the string
        _SlotManager
        BNE.W     Done_SGETCSTRING
        MOVEA.L   spSPointer(A0),A3             ; A3 = the string
        MOVEA.L   A3,A1
        MOVEQ     #1,D2                         ; D2 = the size: 1 for the 0 at the end
        ; The ROM of a card can use 1 to 4 of the 4 byte lanes. The step register has the distances
        ; to the next bytes, one in each byte. See SCALCSTEP.
        BSET      #fConsecBytes,spFlags(A0)
        MOVEQ     #sCalcStep,D0
        _SlotManager
        BNE.S     Done_SGETCSTRING
        MOVE.L    (A0),D1                       ; D1 = the step register
        MOVEQ     #0,D3
        ; From here a bus error goes to SBUSERRPROC, which counts D7 down and tries again. After the
        ; last time it continues at GetCStringBusErr.
        LEA       GetCStringBusErr(PC),A4
        MOVE.L    A4,smBusErrExit(A2)
        MOVE.L    BusErrVct,(A2)                ; save the vector of the system
        MOVE.L    smBusErrProc(A2),BusErrVct
SGETCSTRING.Loop:
        MOVE.W    D4,D7                         ; the tries for this byte
        MOVE.B    (A1),D3                       ; a read of the card
        BEQ.S     SGETCSTRING.EndLoop           ; the end of the string
        MOVE.B    D1,D3                         ; the distance to the next byte
        ADDA.W    D3,A1
SGETCSTRING.nextStep:
        ROR.L     #8,D1                         ; the next distance
        TST.B     D1
        BEQ.S     SGETCSTRING.nextStep          ; 0: unused part of the register
        ADDQ.L    #1,D2
        BRA.S     SGETCSTRING.Loop
SGETCSTRING.EndLoop:
        MOVE.L    (A2),BusErrVct                ; the vector of the system again
        MOVE.L    D2,spSize(A0)
        ; These two flags are for sNewPtr: a block in the current heap, and without zeros.
        BCLR      #fClear,spFlags(A0)
        BCLR      #fSys,spFlags(A0)
        MOVEQ     #sNewPtr,D0                   ; spResult = the block
        _SlotManager
        BNE.S     Done_SGETCSTRING
        MOVE.L    A3,spSPointer(A0)             ; the string
        MOVEQ     #sReadStruct,D0               ; copy spSize bytes to spResult. An error does not dispose of the block
        _SlotManager
        BRA.S     Done_SGETCSTRING

;---------------------------------------------------------------------------------------------------
; GetCStringBusErr                                                                          $003C92
;
; SGETCSTRING continues here when all tries of a read failed. The entry Done_SGETCSTRING is its
; normal end.
;
; In:    A2           the record at SInfoPtr
;        D0           smUnExBusErr, from SBUSERRPROC
; Out:   as SGETCSTRING
; Uses:  D3, D4, D7, A2-A4 get their values at the entry of SGETCSTRING again
; Name:  ours
;---------------------------------------------------------------------------------------------------
GetCStringBusErr:
        MOVE.L    (A2),BusErrVct                ; the vector of the system again
Done_SGETCSTRING:
        MOVE.B    (SP)+,spSlot(A0)
        MOVE.L    (SP)+,spSPointer(A0)          ; the list again
        MOVEM.L   (SP)+,D3-D4/D7/A2-A4
        RTS
