; getMachSpecific.s
; Selectors 'hdwr', 'nubs' and 'slot': the hardware of the machine, from a table with a row for each
; type
; $016CEA-$016DFA
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; getMachSpecific                                                                           $016CEA
;
; Selectors 'hdwr', 'nubs' and 'slot': the hardware of the machine, from a table with a row for each
; type.
;
;     selector   answer for this machine
;     'hdwr'     $19: a VIA, the sound chip (ASC) and an SCC
;     'nubs'     0, the number of NuBus slots
;     'slot'     $10: the slot of the Portable
;
; The bits of 'hdwr' are: 0 = VIA, 1 = VIA2, 2 = RBV, 3 = ASC, 4 = SCC, 5 = OSS, 6 = SCSI with DMA.
; The bits of 'slot' are: 0 = Slot Manager, 1 = NuBus, 2 = SE, 3 = SE/30, 4 = Portable.
;
; Name:  Apple, GestaltFunction.a (called from getSlotInfo, line 1063)
; In:    4(SP).L  address of the answer
;        8(SP).L  the selector
; Out:   $C(SP).W  0 and the answer, or gestaltUnknownErr: the table does not have the machine
; Uses:  D0, D1, A0
; Doc:   the bits: Interfaces/AIncludes/GestaltEqu.a:300-305 and 451-456,
;        Internal/Asm/GestaltPrivateEqu.a:327-330
;---------------------------------------------------------------------------------------------------
getMachSpecific:
        LEA       getMachSpecific.selectors(PC),A0
        ; D1 = the offset of the selector in its list. It is also the offset of the answer in a row.
        MOVEQ     #0,D1
getMachSpecific.selectLoop:
        MOVE.L    0(A0,D1.L),D0
        CMP.L     8(SP),D0
        BEQ.S     getMachSpecific.foundIt
        TST.L     D0
        BEQ.S     getMachSpecific.unknown       ; the end of the list
        ADDQ.L    #4,D1
        BRA.S     getMachSpecific.selectLoop
getMachSpecific.foundIt:
        MOVEA.L   ExpandMem,A0
        MOVEA.L   emGestalt(A0),A0
        MOVE.W    gesMachine(A0),D0
        CMP.W     getMachSpecific.last(PC),D0
        BGT.S     getMachSpecific.unknown       ; a later machine
        SUBQ.L    #1,D0                         ; the types start at 1
        LSL.W     #2,D0                         ; the row: 3 longs for each type
        MULU.W    getMachSpecific.count(PC),D0
        LEA       getMachSpecific.rows(PC),A0
        ADDA.W    D0,A0
        MOVE.L    0(A0,D1.L),D0
        MOVEA.L   4(SP),A0
        MOVE.L    D0,(A0)
        CLR.W     $C(SP)                        ; no error
getMachSpecific.exit:
        MOVEA.L   (SP)+,A0
        ADDQ.L    #8,SP
        JMP       (A0)
getMachSpecific.unknown:
        MOVE.W    #gestaltUnknownErr,$C(SP)
        BRA.S     getMachSpecific.exit
getMachSpecific.count:
        DC.W      3                             ; the number of selectors, and of longs in a row
getMachSpecific.selectors:
        DC.L  'hdwr','nubs','slot',0
getMachSpecific.last:
        DC.W      14                            ; the last type of machine in the table
getMachSpecific.rows:
        DC.L      $11,0,0                       ; 'hdwr', 'nubs', 'slot' of type 1: 128K and 512K
        DC.L      $11,0,0                       ; 2: Macintosh XL
        DC.L      $11,0,0                       ; 3: 512K enhanced
        DC.L      $11,0,0                       ; 4: Plus
        DC.L      $11,0,4                       ; 5: SE
        DC.L      $1B,6,3                       ; 6: II
        DC.L      $1B,6,3                       ; 7: IIx
        DC.L      $1B,3,3                       ; 8: IIcx
        DC.L      $1B,3,$B                      ; 9: SE/30
        DC.L      $19,0,$10                     ; 10: Portable
        DC.L      $1D,3,3                       ; 11: IIci
        DC.L      $59,6,3                       ; 12: BoxFlag 6, Four Square, a machine that Apple did not sell (InternalOnlyEqu.a:634)
        DC.L      $79,6,3                       ; 13: IIfx
        DC.L      $1D,6,3                       ; 14: BoxFlag 8, a machine that Apple did not sell. InternalOnlyEqu.a:636 gives it 3 slots
