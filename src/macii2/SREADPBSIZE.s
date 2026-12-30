; SREADPBSIZE.s
; Finds an entry of an sResource list, and reads the first long of its data
; $004708-$0047AA
;
; The start of SREADBYTE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SREADPBSIZE                                                                               $004708
;
; Finds an entry of an sResource list, and reads the first long of its data. This is the size of an
; sBlock, but SREADLONG uses the call for each long.
;
; In:    A0           the parameter block (SpBlock)
;        spSPointer   the list
;        spId         the ID of the entry
;        spFlags      fCkReserved = 1: the high byte of the long must be 0
; Out:   D0           0, or an error, for example smReservedErr = the high byte is not 0
;        spSize       the long
;        spSPointer   the first byte after it
; Uses:  D0-D2, A1
; Apple: OS/SlotMgr/SlotMgr.a:3222-3292 (ReadPBSize), in different code
; Doc:   Inside Macintosh V-453
;---------------------------------------------------------------------------------------------------
SREADPBSIZE:
        MOVEM.L   D3-D5/D7/A2-A3,-(SP)
        MOVE.B    spSlot(A0),-(SP)
        MOVEQ     #sPtrToSlot,D0
        _SlotManager
        BNE.W     Done_SREADPBSIZE
        MOVEQ     #sFindSInfoRecPtr,D0
        _SlotManager
        BNE.W     Done_SREADPBSIZE
        MOVEA.L   (A0),A2
        MOVE.W    siTOConst(A2),D5              ; D5 = how many times to try a read
        MOVEA.L   SInfoPtr,A2                   ; A2 = the record with the bus error vector
        MOVEQ     #sFindStruct,D0               ; spSPointer = the data
        _SlotManager
        BNE.W     Done_SREADPBSIZE
        MOVEQ     #0,D4
        MOVEA.L   spSPointer(A0),A1
        MOVEQ     #3,D3                         ; 4 bytes
        BSET      #fConsecBytes,spFlags(A0)
        MOVEQ     #sCalcStep,D0
        _SlotManager
        BNE.S     Done_SREADPBSIZE
        MOVE.L    (A0),D1
        MOVEQ     #0,D2
        LEA       ReadPBSizeBusErr(PC),A3
        MOVE.L    A3,smBusErrExit(A2)
        MOVE.L    BusErrVct,(A2)
        MOVE.L    smBusErrProc(A2),BusErrVct
SREADPBSIZE.nextByte:
        LSL.L     #8,D4
        MOVE.W    D5,D7
        MOVE.B    (A1),D4                       ; a read of the card
        MOVE.B    D1,D2                         ; the distance to the next byte
        ADDA.W    D2,A1
SREADPBSIZE.nextStep:
        ROR.L     #8,D1
        TST.B     D1
        BEQ.S     SREADPBSIZE.nextStep
        DBF       D3,SREADPBSIZE.nextByte
        MOVE.L    (A2),BusErrVct                ; the vector of the system again
        MOVE.L    D4,spSize(A0)
        MOVE.L    A1,spSPointer(A0)
        BTST      #fCkReserved,spFlags(A0)
        BEQ.S     Done_SREADPBSIZE              ; no test. D0 is 0, from sCalcStep or SBUSERRPROC
        MOVE.L    #-$1000000,D2
        AND.L     spSize(A0),D2
        BEQ.S     SREADPBSIZE.good
        MOVE.L    #smReservedErr,D0
        BRA.S     Done_SREADPBSIZE
SREADPBSIZE.good:
        MOVEQ     #0,D0
        BRA.S     Done_SREADPBSIZE

;---------------------------------------------------------------------------------------------------
; ReadPBSizeBusErr                                                                          $00479C
;
; SREADPBSIZE continues here when all tries of a read failed. The entry Done_SREADPBSIZE is its
; normal end.
;
; In:    A2           the record at SInfoPtr
;        D0           smUnExBusErr, from SBUSERRPROC
; Out:   as SREADPBSIZE
; Uses:  D3-D5, D7, A2, A3 get their values at the entry of SREADPBSIZE again
; Name:  ours
;---------------------------------------------------------------------------------------------------
ReadPBSizeBusErr:
        MOVE.L    (A2),BusErrVct                ; the vector of the system again
Done_SREADPBSIZE:
        MOVE.B    (SP)+,spSlot(A0)
        MOVEM.L   (SP)+,D3-D5/D7/A2-A3
        RTS
