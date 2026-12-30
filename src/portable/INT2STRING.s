; INT2STRING.s
; Makes a string of the digits of an integer, the last digit first
; $01ACF4-$01AD18
;
; The start of CHARCOMP.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; INT2STRING                                                                                $01ACF4
;
; Makes a string of the digits of an integer, the last digit first.
;
; In:    D0.W  the integer, 0 or more
;        A0    space for the string
; Out:   (A0 at the call)  the string
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:3489-3511
;---------------------------------------------------------------------------------------------------
INT2STRING:
        EXT.L     D0
        MOVEA.L   A0,A1
        MOVE.B    #1,(A0)+                      ; the exit replaces this length
        MOVE.L    A0,D1
INT2STRING.L1:
        DIVU.W    #$A,D0                        ; the remainder goes into the high word
        SWAP      D0
        ADDI.B    #'0',D0
        MOVE.B    D0,(A0)+
        SWAP      D0
        EXT.L     D0
        BNE.S     INT2STRING.L1
        SUB.L     A0,D1                         ; - length
        NEG.W     D1
        MOVE.B    D1,(A1)
        RTS
