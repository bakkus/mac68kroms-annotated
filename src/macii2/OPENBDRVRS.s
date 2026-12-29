; OPENBDRVRS.s
; Executes the boot code of a card, from its sResource sBoot
; $001310-$001370
;
; The start of GNEFilter.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; OPENBDRVRS                                                                                $001310
;
; Executes the boot code of a card, from its sResource sBoot. The code loads all drivers of the
; card. OPENSLOTS calls this for a card with such code.
;
; In:    A0.L  a Slot Manager block (spBlock) with spSlot, spId and spSPointer of the sResource
; Out:   none
; Uses:  none
; Apple: OS/StartMgr/StartBoot.a:820-868
;---------------------------------------------------------------------------------------------------
OPENBDRVRS:
        MOVE.B    spSlot(A0),-(SP)
        MOVE.B    spId(A0),-(SP)
        MOVEM.L   D0-D3/A0-A1,-(SP)
        SUBA.W    #$18,SP                       ; space for the data for the code (seBlock)
        MOVEA.L   SP,A1
        MOVE.L    A1,spSExecPBlk(A0)
        MOVE.L    A0,D3                         ; D3 = the spBlock
        SUBQ.L    #2,SP                         ; space for 2 bytes
        MOVEA.L   SP,A0
        _GetOSDefault                           ; which operating system does the user want?
        MOVE.W    (SP)+,D2                      ; D2 = a reserved byte and the type of the system
        MOVEA.L   D3,A0
        MOVE.B    spSlot(A0),seSlot(A1)
        MOVE.B    spId(A0),seSRsrcId(A1)
        CLR.B     sePartition(A1)
        CLR.B     seDevice(A1)
        MOVE.B    D2,seOSType(A1)
        LSR.L     #8,D2
        MOVE.B    D2,seReserved(A1)
        MOVE.B    #sbState1,seBootState(A1)     ; tells the code: load the drivers
        MOVE.B    #sRsrcBootRec,spId(A0)
        MOVEQ     #sExec,D0                     ; copies the code to RAM and executes it
        _SlotManager
        ADDA.W    #$18,SP
        MOVEM.L   (SP)+,D0-D3/A0-A1
        MOVE.B    (SP)+,spId(A0)
        MOVE.B    (SP)+,spSlot(A0)
        RTS
