; EXPMATCHING.s
; Looks for an exponent in the text of FormatStr2X: for a positive or a negative one
; $01A74E-$01A79E
;
; The start of CHARCOMP.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; EXPMATCHING                                                                               $01A74E
;
; Looks for an exponent in the text of FormatStr2X: for a positive or a negative one. It compares
; the longer text first, because one can be the start of the other, such as 'E' and 'E-'.
;
; In:    8(SP).L  the text for a positive exponent: npPePlus, or npPeMinusPlus if the format has
;                 tokEMinus. The text for a negative one is npPeMinus
;        4(SP).L  the frame of XFORMSTR2X
; Out:   12(SP).B  -1 if there is an exponent, 0 if not. The routine removes the arguments
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:2584-2643
;---------------------------------------------------------------------------------------------------
EXPMATCHING:
        LINK.W    A6,#-4
        MOVEM.L   A3-A4,-(SP)
        MOVEA.L   8(A6),A3
        MOVEA.L   s2xParts(A3),A4
        LEA       npPeMinus(A4),A1
        MOVEA.L   IntlSpec,A4
        MOVEA.L   sVectCond(A4),A4
        MOVEA.L   $C(A6),A0
        MOVE.W    (A0),D0
        CMP.W     (A1),D0
        BLT.S     EXPMATCHING.bigEMinus
        MOVE.L    A0,-(SP)                      ; the first one: positive
        MOVE.L    A1,-(SP)
        MOVE.L    #'-'<<16+'+',-(SP)            ; the sign for the first one is in the low word
        MOVE.L    A6,-(SP)
        JSR       (A4)
        BRA.S     EXPMATCHING.out
EXPMATCHING.bigEMinus:
        MOVE.L    A1,-(SP)
        MOVE.L    A0,-(SP)
        MOVE.L    #'+'<<16+'-',-(SP)
        MOVE.L    A6,-(SP)
        JSR       (A4)
EXPMATCHING.out:
        MOVEM.L   (SP)+,A3-A4
        MOVE.W    #8,D0
        BRA.W     STDUNLINK
