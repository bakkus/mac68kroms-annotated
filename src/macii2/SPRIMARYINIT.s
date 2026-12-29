; SPRIMARYINIT.s
; Executes the start code (PrimaryInit) of each good card
; $0044B4-$004564
;
; The start of SREADBYTE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SPRIMARYINIT                                                                              $0044B4
;
; Executes the start code (PrimaryInit) of each good card, from slot $9 to slot $E. The code is an
; entry of the board sResource, which each card must have. At a start of the Mac the interrupts are
; off at this time.
;
; In:    A0           the parameter block (SpBlock)
;        spFlags      fWarmStart: the start code gets it in seFlags
; Out:   D0           0
;        siInitStatusA, siInitStatusV, siState   the result, in the sInfo record of each slot
; Uses:  D0, D2, A1
; Apple: OS/SlotMgr/SlotMgrInit.a:1152-1242 (InitPrimary), in different code
; Doc:   Inside Macintosh V-452; Designing Cards and Drivers, page 8-18
;---------------------------------------------------------------------------------------------------
SPRIMARYINIT:
        MOVEM.L   D3-D4/A2,-(SP)
        MOVEQ     #sFirstSlot,D2                ; D2 = the slot
        SUBA.W    #$18,SP                       ; a parameter block for the start code (SEBlock)
        MOVEA.L   SP,A2
        MOVE.L    A2,spSExecPBlk(A0)
SPRIMARYINIT.nextSlot:
        MOVE.B    D2,spSlot(A0)
        MOVEQ     #sFindSInfoRecPtr,D0
        _SlotManager
        BNE.W     SPRIMARYINIT.slotDone
        MOVEA.L   (A0),A1                       ; A1 = the sInfo record
        TST.W     siInitStatusA(A1)
        BNE.S     SPRIMARYINIT.slotDone         ; no card, or a bad one
        ; Find the board sResource: the first of the type catBoard, 0, 0, 0 in this slot.
        MOVE.L    #$10000,spCategory(A0)        ; spCategory = catBoard, spCType = typBoard
        CLR.L     spDrvrSW(A0)
        CLR.B     spTBMask(A0)                  ; all 4 words must agree
        MOVE.B    D2,spSlot(A0)
        CLR.B     spId(A0)
        CLR.B     spExtDev(A0)
        MOVEQ     #sNextTypeSRsrc,D0
        _SlotManager
        BNE.S     SPRIMARYINIT.noBoard
        CMP.B     spSlot(A0),D2
        BEQ.S     SPRIMARYINIT.gotBoard         ; it is in this slot, not in a later one
SPRIMARYINIT.noBoard:
        MOVE.W    #smNoBoardSRsrc,siInitStatusA(A1)
        BRA.S     SPRIMARYINIT.slotDone
        ; Execute its entry primaryInit.
SPRIMARYINIT.gotBoard:
        MOVE.B    spId(A0),seSRsrcId(A2)
        MOVE.B    spSlot(A0),(A2)               ; seSlot
        MOVE.B    spFlags(A0),seFlags(A2)
        CLR.W     seStatus(A2)
        MOVE.B    #primaryInit,spId(A0)
        MOVEQ     #sExec,D0
        _SlotManager
        CMPI.L    #smBadRefId,D0
        BEQ.S     SPRIMARYINIT.slotDone         ; the card has no start code: no error
        CMPI.L    #smBadsList,D0
        BEQ.S     SPRIMARYINIT.slotDone
        MOVE.B    #statePInit,siState(A1)
        MOVE.W    D0,siInitStatusA(A1)
        MOVE.W    seStatus(A2),siInitStatusV(A1) ; the result that the code itself gives
        BPL.S     SPRIMARYINIT.slotDone
        MOVE.W    #smInitStatVErr,siInitStatusA(A1) ; negative: the card is not usable
SPRIMARYINIT.slotDone:
        ADDQ.W    #1,D2
        CMPI.W    #sLastSlot,D2
        BLE.W     SPRIMARYINIT.nextSlot
        ADDA.W    #$18,SP
        MOVEQ     #0,D0
        MOVEM.L   (SP)+,D3-D4/A2
        RTS
