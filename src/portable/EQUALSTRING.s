; EQUALSTRING.s
; Compares two Pascal strings with the trap _CmpString
; $0172F6-$01733C
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; EQUALSTRING                                                                               $0172F6
;
; Compares two Pascal strings with the trap _CmpString. The two Booleans select one of the 4 forms
; of the trap. The routine has the form of Pascal: it removes its arguments.
;
; Name:  Apple, EqualString in OSTraps.a:1012
; In:    $C(SP).L  the first string
;        8(SP).L  the second string
;        6(SP).B  TRUE: a capital letter and its small letter are different
;        4(SP).B  TRUE: a letter with an accent is different from the letter without it
; Out:   $10(SP).B  TRUE = the strings are equal
; Uses:  D0, A0, A1
; Apple: Libs/InterfaceSrcs/OSTraps.a:1010-1044
;---------------------------------------------------------------------------------------------------
EQUALSTRING:
        LINK.W    A6,#0
        MOVEA.L   $10(A6),A0
        MOVEA.L   $C(A6),A1
        MOVEQ     #0,D0
        MOVE.B    (A0)+,D0
        SWAP      D0
        MOVE.B    (A1)+,D0                      ; D0 = the 2 lengths: that of the first string in the high word
        TST.B     8(A6)
        BEQ.S     EQUALSTRING.noMarks           ; ignore accents
        TST.B     $A(A6)
        BEQ.S     EQUALSTRING.noCase            ; ignore the case
        _CmpString +$400                        ; CASE
        BRA.S     EQUALSTRING.strDone
EQUALSTRING.noCase:
        _CmpString
        BRA.S     EQUALSTRING.strDone
EQUALSTRING.noMarks:
        TST.B     $A(A6)
        BEQ.S     EQUALSTRING.neither
        _CmpString +$600                        ; MARKS and CASE
        BRA.S     EQUALSTRING.strDone
EQUALSTRING.neither:
        _CmpString +$200                        ; MARKS
EQUALSTRING.strDone:
        EORI.B    #1,D0                         ; the trap gives 0 for equal
        MOVE.B    D0,$14(A6)
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$C,SP
        JMP       (A0)
