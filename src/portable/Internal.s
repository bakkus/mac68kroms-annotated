; Internal.s
; Selectors 'vers', 'tabl', $D and 7 of Gestalt: its version, its table and 2 signatures
; $016DFA-$016E4C
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; Internal                                                                                  $016DFA
;
; The answers about Gestalt itself:
;
;     selector   answer
;     'vers'     1, the version of Gestalt
;     'tabl'     the handle of the table of selectors
;     $D         'bbmc', a signature
;     7          'carl', a signature
;
; INITGESTALT gives this function only these 4 selectors. For a different one, the function returns
; the answer 0 and no error.
;
; Name:  Apple, GestaltFunction.a:1428
; In:    4(SP).L  address of the answer
;        8(SP).L  the selector
; Out:   $C(SP).W  0
; Uses:  D0, A0, A1
; Apple: OS/Gestalt/GestaltFunction.a:1428-1446
;---------------------------------------------------------------------------------------------------
Internal:
        MOVE.L    8(SP),D0
        CMPI.L    #'vers',D0
        BEQ.S     Internal.version
        CMPI.L    #'tabl',D0
        BEQ.S     Internal.tableHdl
        CMPI.L    #$D,D0
        BEQ.S     Internal.bbm
        CMPI.L    #7,D0
        BNE.S     Internal.exit                 ; does not occur
        MOVE.L    #'carl',D0
        BRA.S     Internal.store
Internal.bbm:
        MOVE.L    #'bbmc',D0
        BRA.S     Internal.store
Internal.version:
        MOVEQ     #1,D0
        BRA.S     Internal.store
Internal.tableHdl:
        MOVEA.L   ExpandMem,A0
        MOVEA.L   emGestalt(A0),A1
        MOVE.L    gesTable(A1),D0
Internal.store:
        MOVEA.L   4(SP),A0
        MOVE.L    D0,(A0)
        CLR.W     $C(SP)                        ; no error
Internal.exit:
        MOVEA.L   (SP)+,A0
        ADDQ.L    #8,SP
        JMP       (A0)
