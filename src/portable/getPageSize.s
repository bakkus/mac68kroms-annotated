; getPageSize.s
; Selector 'pgsz': the size of a page of memory
; $0169B0-$0169FE
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; getPageSize                                                                               $0169B0
;
; Selector 'pgsz': the size of a page of memory. For a processor before the 68020 there are no
; pages. Thus the result is an error in this machine.
;
; Name:  Apple, GestaltFunction.a:646
; In:    4(SP).L  address of the answer
;        8(SP).L  the selector
; Out:   $C(SP).W  0 and the answer, or gestaltUnknownErr
; Uses:  D0, D1, A0
; Apple: OS/Gestalt/GestaltFunction.a:646-693 (a later version)
;---------------------------------------------------------------------------------------------------
getPageSize:
        CMPI.B    #cpu68020,CPUFlag
        BLT.S     getPageSize.noPages           ; 68000: always so in this machine
        CMPI.B    #3,MMUType                    ; 3 = 68851, 4 = 68030
        BLT.S     getPageSize.normalSize        ; no 68851 and no 68030
        MOVEA.L   ExpandMem,A0
        MOVEA.L   emGestalt(A0),A0
        LEA       gesScratch(A0),A0             ; the register can go only to memory
        PMOVE     TC,(A0)
        MOVE.W    (A0),D1
        LSR.W     #4,D1                         ; bits 4-7 of the high word: the number of address bits in a page
        ANDI.L    #$F,D1
        MOVEQ     #1,D0
        LSL.L     D1,D0                         ; 2 to this power
        BRA.S     getPageSize.saveResult
getPageSize.normalSize:
        MOVE.L    #$8000,D0                     ; 32 KB
getPageSize.saveResult:
        MOVEA.L   4(SP),A0
        MOVE.L    D0,(A0)
        CLR.W     $C(SP)                        ; no error
getPageSize.exit:
        MOVEA.L   (SP)+,A0
        ADDQ.L    #8,SP
        JMP       (A0)
getPageSize.noPages:
        MOVE.W    #gestaltUnknownErr,$C(SP)
        BRA.S     getPageSize.exit
