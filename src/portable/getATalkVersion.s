; getATalkVersion.s
; Selector 'atlk': the version of AppleTalk, from the driver .MPP
; $016AC0-$016AEE
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; getATalkVersion                                                                           $016AC0
;
; Selector 'atlk': the version of AppleTalk, from the driver .MPP. The answer is 0 if AppleTalk does
; not use port B.
;
; Name:  Apple, GestaltFunction.a:865
; In:    4(SP).L  address of the answer
;        8(SP).L  the selector
; Out:   $C(SP).W  0
; Uses:  D0, D1, A0
; Apple: OS/Gestalt/GestaltFunction.a:865-885
;---------------------------------------------------------------------------------------------------
getATalkVersion:
        MOVEQ     #0,D0
        TST.B     PortBUse
        BMI.S     getATalkVersion.ATalkVersDone ; negative: port B is free
        MOVE.B    SPConfig,D1
        ANDI.B    #$F,D1                        ; the low 4 bits are for port B
        CMPI.B    #useATalk,D1
        BNE.S     getATalkVersion.ATalkVersDone ; a different driver has the port
        MOVEA.L   ABusDCE,A0
        MOVE.B    dCtlQueue+1(A0),D0            ; a driver has its version here
getATalkVersion.ATalkVersDone:
        MOVEA.L   4(SP),A0
        MOVE.L    D0,(A0)
        CLR.W     $C(SP)                        ; no error
        MOVEA.L   (SP)+,A0
        ADDQ.L    #8,SP
        JMP       (A0)
