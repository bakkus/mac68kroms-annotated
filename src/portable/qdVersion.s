; qdVersion.s
; Selector 'qd  ': the version of QuickDraw: 0 = QuickDraw without color, 1 = Color QuickDraw, 2 =
; 32-Bit QuickDraw
; $016A8C-$016AC0
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; qdVersion                                                                                 $016A8C
;
; Selector 'qd  ': the version of QuickDraw: 0 = QuickDraw without color, 1 = Color QuickDraw, 2 =
; 32-Bit QuickDraw. ROM85 is $7FFF in this machine, thus the answer is 0 here.
;
; Name:  Apple, GestaltFunction.a:826
; In:    4(SP).L  address of the answer
;        8(SP).L  the selector
; Out:   $C(SP).W  0
; Uses:  D0, D2, A0
; Apple: OS/Gestalt/GestaltFunction.a:826-858 (a later version: the answers are $000, $100, $2xx)
;---------------------------------------------------------------------------------------------------
qdVersion:
        CMPI.W    #$3FFF,ROM85                  ; $3FFF = the first ROM with Color QuickDraw
        BGT.S     qdVersion.noCQD               ; no color
        MOVE.W    #-$5761,D0                    ; the trap _Unimplemented ($A89F)
        _GetToolTrapAddress
        MOVE.L    A0,D2
        MOVE.L    #$AB03,D0                     ; a trap of 32-Bit QuickDraw
        _GetToolTrapAddress
        MOVEQ     #1,D0
        CMP.L     A0,D2
        BEQ.S     qdVersion.qdDone              ; that trap has no routine
        MOVEQ     #2,D0
        BRA.S     qdVersion.qdDone
qdVersion.noCQD:
        MOVEQ     #0,D0                         ; no Color QuickDraw
qdVersion.qdDone:
        MOVEA.L   4(SP),A0
        MOVE.L    D0,(A0)
        CLR.W     $C(SP)                        ; no error
        MOVEA.L   (SP)+,A0
        ADDQ.L    #8,SP
        JMP       (A0)
