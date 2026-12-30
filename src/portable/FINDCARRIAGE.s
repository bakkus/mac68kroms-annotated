; FINDCARRIAGE.s
; Looks for the first CR in a text
; $0193AC-$0193C6
;
; The start of STYLEDLINEBREAK.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; FINDCARRIAGE                                                                              $0193AC
;
; Looks for the first CR in a text.
;
; In:    A0    the text
;        D0.W  number of bytes
; Out:   D0.B  -1 if there is a CR, 0 if not
;        D1.W  number of bytes up to the CR and with it, or all bytes if there is no CR
; Uses:  D0-D2, A0
; Apple: Toolbox/ScriptMgr/ScriptMgrExtensions.a:2386-2409
;---------------------------------------------------------------------------------------------------
FINDCARRIAGE:
        MOVE.W    D0,D1
        MOVE.B    #$D,D2
        BRA.S     FINDCARRIAGE.CheckLength
FINDCARRIAGE.CarriageLoop:
        CMP.B     (A0)+,D2
FINDCARRIAGE.CheckLength:
        DBEQ      D0,FINDCARRIAGE.CarriageLoop  ; the MOVE.B has cleared Z, thus the loop starts
        BEQ.S     FINDCARRIAGE.GotCarriage
        SF        D0
        BRA.S     FINDCARRIAGE.FindCarriageDone
FINDCARRIAGE.GotCarriage:
        SUB.W     D0,D1
        ST        D0
FINDCARRIAGE.FindCarriageDone:
        RTS
