; PROCESSLEAD.s
; Puts the code for a digit into formString, and counts it: before or after the decimal character
; $019E3A-$019E72
;
; The start of CHARCOMP.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PROCESSLEAD                                                                               $019E3A
;
; Puts the code for a digit into formString, and counts it: before or after the decimal character.
; The digits of an exponent are not counted.
;
; In:    D0.W  the code: tokLeader, tokNonLeader or tokZeroLead
;        A6    the frame of XSTR2FORM
; Out:   none
; Uses:  D0, D1, A0
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:902-945
;---------------------------------------------------------------------------------------------------
PROCESSLEAD:
        MOVEA.L   s2fOut(A6),A0
        MOVE.W    -s2fOutIdx(A6),D1
        MOVE.B    D0,formString(A0,D1.W)
        ADDQ.W    #1,-s2fOutIdx(A6)
        MOVE.W    -s2fFlags(A6),D0
        ANDI.L    #fEMEP,D0
        BNE.S     PROCESSLEAD.out               ; a digit of the exponent
        MOVE.B    -s2fForm(A6),D0
        EXT.W     D0
        ADD.W     D0,D0
        BTST      #fIsDecimal,-s2fFlags(A6)
        BEQ.S     PROCESSLEAD.noDec
        ADDQ.W    #1,postDig(A0,D0.W)
        BRA.S     PROCESSLEAD.out
PROCESSLEAD.noDec:
        ADDQ.W    #1,preDig(A0,D0.W)            ; before the decimal character
PROCESSLEAD.out:
        RTS
