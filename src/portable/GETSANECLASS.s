; GETSANECLASS.s
; Asks SANE for the class of a number
; $019B96-$019BA8
;
; The start of CHARCOMP.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GETSANECLASS                                                                              $019B96
;
; Asks SANE for the class of a number.
;
; In:    A1    the number (80 bits)
; Out:   D0.W  the class. It is negative for a negative number: 1 signaling NaN, 2 quiet NaN,
;              3 infinity, 4 zero, 5 normal, 6 denormal
; Uses:  D0, A0
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:313-321
;---------------------------------------------------------------------------------------------------
GETSANECLASS:
        CLR.W     -(SP)                         ; space for the class
        MOVEA.L   SP,A0
        MOVE.L    A1,-(SP)
        MOVE.L    A0,-(SP)
        MOVE.W    #FOCLASS,-(SP)
        _FP68K
        MOVE.W    (SP)+,D0
        RTS
