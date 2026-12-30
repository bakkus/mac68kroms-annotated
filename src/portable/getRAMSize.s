; getRAMSize.s
; Selectors 'ram ' and 'lram': the size of the RAM
; $0169FE-$016A40
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; getRAMSize                                                                                $0169FE
;
; Selectors 'ram ' and 'lram': the size of the RAM. In this machine both are MemTop at the start of
; the system, thus the RAM disk of .EDisk is a part of it. Only a machine with an RBV chip has a
; different answer for 'lram'.
;
; Name:  Apple, GestaltFunction.a:708
; In:    4(SP).L  address of the answer
;        8(SP).L  the selector
; Out:   $C(SP).W  0
; Uses:  D0, A0, A1
; Apple: OS/Gestalt/GestaltFunction.a:708-719 (a later version)
;---------------------------------------------------------------------------------------------------
getRAMSize:
        CMPI.L    #'lram',8(SP)
        BNE.S     getRAMSize.physicalSize       ; 'ram '
        MOVE.L    #'hdwr',D0
        _Gestalt
        TST.L     D0
        BNE.S     getRAMSize.physicalSize
        MOVE.L    A0,D0
        ANDI.L    #4,D0                         ; bit 2: the machine has an RBV
        BEQ.S     getRAMSize.physicalSize       ; no: always so in this machine
        MOVE.L    $1EF4,D0                      ; a variable of the machine with the RBV
        BRA.S     getRAMSize.gotMemSize
getRAMSize.physicalSize:
        MOVEA.L   ExpandMem,A1                  ; also 'lram' without an RBV
        MOVEA.L   emGestalt(A1),A1
        MOVE.L    gesRAMSize(A1),D0
getRAMSize.gotMemSize:
        MOVEA.L   4(SP),A0
        MOVE.L    D0,(A0)
        CLR.W     $C(SP)                        ; no error
        MOVEA.L   (SP)+,A0
        ADDQ.L    #8,SP
        JMP       (A0)
