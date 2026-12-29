; STARTSDECLMGR.s
; Starts the Slot Manager
; $004152-$0041DC
;
; The start of SREADBYTE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; STARTSDECLMGR                                                                             $004152
;
; Starts the Slot Manager. The routine makes the jump table, looks for the cards, makes the table of
; all sResources, checks the parameter RAM of each slot and executes the start code of good cards.
;
; In:    D0.B         spFlags: bit 2 (fWarmStart) is 1 at a warm start
; Out:   D0           0, or the first step that failed, a code for the failure screen: sdmJTInitErr,
;                     sdmInitErr, sdmSRTInitErr, sdmPRAMInitErr or sdmPriInitErr
; Uses:  D0, A0
; Apple: OS/SlotMgr/SlotMgrInit.a:381-488, in different code: there each step does one slot
;---------------------------------------------------------------------------------------------------
STARTSDECLMGR:
        BRA.W     StartSlotMgr

;---------------------------------------------------------------------------------------------------
; InitJmpTbl                                                                                $004156
;
; Makes the jump table of the Slot Manager in the system heap, from the table of offsets in the ROM.
; In RAM, a patch can change it.
;
; In:    none
; Out:   D0           0, or smNoJmpTbl
;        SDMJmpTblPtr the table: 52 addresses, 0 = no such call. -1 after an error
; Uses:  D0
; Name:  Apple, SlotMgrInit.a:230
; Apple: OS/SlotMgr/SlotMgrInit.a:221-262. There an offset starts at
;        its word, not at the start of the table
;---------------------------------------------------------------------------------------------------
InitJmpTbl:
        MOVEM.L   D1-D3/A0-A3,-(SP)
        MOVE.L    #$D0,D0                       ; 4 bytes for each selector from 0 to $33
        _NewPtrSysClear
        BEQ.S     InitJmpTbl.fill
        MOVE.L    #smNoJmpTbl,D0
        MOVE.L    MinusOne,SDMJmpTblPtr
        BRA.S     InitJmpTbl.done
InitJmpTbl.fill:
        MOVE.L    A0,SDMJmpTblPtr
        MOVEQ     #0,D2                         ; no effect: the MOVE.W and the ADDA.W use only the low word
        MOVEQ     #$33,D0                       ; 52 entries. The table in the ROM has 53, but the last is 0
        MOVEQ     #0,D1                         ; no effect
        LEA       SDMJUMPTABLE(PC),A1
InitJmpTbl.next:
        LEA       SDMJUMPTABLE(PC),A2           ; each offset counts from the start of the table
        MOVE.W    (A1)+,D2
        BNE.S     InitJmpTbl.store              ; there is such a call
        SUBA.L    A2,A2                         ; 0: the selector has no routine
InitJmpTbl.store:
        ADDA.W    D2,A2
        MOVE.L    A2,(A0)+
        DBF       D0,InitJmpTbl.next
        MOVEQ     #0,D0
InitJmpTbl.done:
        MOVEM.L   (SP)+,D1-D3/A0-A3
        TST.W     D0
        RTS
StartSlotMgr:
        ; The code of STARTSDECLMGR. The parameter block for all steps is on the stack.
        SUBA.W    #$38,SP
        MOVEA.L   SP,A0
        MOVE.B    D0,spFlags(A0)                ; fWarmStart for the start code of the cards
        BSR.S     InitJmpTbl
        BEQ.S     InitJmpTbl.initSInfo
        MOVEQ     #sdmJTInitErr,D0
        BRA.S     InitJmpTbl.exit
InitJmpTbl.initSInfo:
        MOVEQ     #initSDeclMgr,D0              ; look at each slot
        _SlotManager
        BEQ.S     InitJmpTbl.initSRT
        MOVEQ     #sdmInitErr,D0
        BRA.S     InitJmpTbl.exit
InitJmpTbl.initSRT:
        MOVEQ     #sInitSRsrcTable,D0           ; the table of all sResources
        _SlotManager
        BEQ.S     InitJmpTbl.initPRAM
        MOVEQ     #sdmSRTInitErr,D0
        BRA.S     InitJmpTbl.exit
InitJmpTbl.initPRAM:
        MOVEQ     #sInitPRAMRecs,D0             ; the parameter RAM of each slot
        _SlotManager
        BEQ.S     InitJmpTbl.initCards
        MOVEQ     #sdmPRAMInitErr,D0
        BRA.S     InitJmpTbl.exit
InitJmpTbl.initCards:
        MOVEQ     #sPrimaryInit,D0              ; the start code of the cards
        _SlotManager
        BEQ.S     InitJmpTbl.exit
        MOVEQ     #sdmPriInitErr,D0
InitJmpTbl.exit:
        ADDA.W    #$38,SP
        TST.W     D0
        RTS
