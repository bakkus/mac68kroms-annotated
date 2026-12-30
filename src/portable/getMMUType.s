; getMMUType.s
; Selector 'mmu ': the type of the memory unit: 0 = none, 1 = 68851 or more by MMUType
; $01697C-$0169B0
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; getMMUType                                                                                $01697C
;
; Selector 'mmu ': the type of the memory unit: 0 = none, 1 = 68851 or more by MMUType. The start of
; this machine clears MMUType, thus the answer is 0 here.
;
; Name:  Apple, GestaltFunction.a:593
; In:    4(SP).L  address of the answer
;        8(SP).L  the selector
; Out:   $C(SP).W  0
; Uses:  D0, A0
; Apple: OS/Gestalt/GestaltFunction.a:1858-1879 (a later version, at the start of the system)
;---------------------------------------------------------------------------------------------------
getMMUType:
        MOVEA.L   ExpandMem,A0
        MOVEA.L   emGestalt(A0),A0
        MOVE.W    gesMachine(A0),D0
        CMPI.W    #5,D0                         ; the Macintosh SE or later?
        BLT.S     getMMUType.noMMU
        MOVEQ     #0,D0
        MOVE.B    MMUType,D0
        CMPI.B    #3,D0                         ; 3 = 68851, 4 = 68030
        BLT.S     getMMUType.noMMU              ; less than 3: none
        SUBQ.W    #2,D0
        BRA.S     getMMUType.MMUDone
getMMUType.noMMU:
        MOVEQ     #0,D0
getMMUType.MMUDone:
        MOVEA.L   4(SP),A0
        MOVE.L    D0,(A0)
        CLR.W     $C(SP)                        ; no error
        MOVEA.L   (SP)+,A0
        ADDQ.L    #8,SP
        JMP       (A0)
