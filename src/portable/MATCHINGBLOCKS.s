; MATCHINGBLOCKS.s
; Compares a text of the NumberParts, such as 'E+', with the text of FormatStr2X
; $01A5EC-$01A644
;
; The start of CHARCOMP.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; MATCHINGBLOCKS                                                                            $01A5EC
;
; Compares a text of the NumberParts, such as 'E+', with the text of FormatStr2X. Uppercase and
; lowercase are equal. If all characters are equal, the index of the text goes to the end of it.
;
; In:    8(SP).L  the text of the NumberParts, a WideCharArr
;        4(SP).L  the frame of XFORMSTR2X
; Out:   12(SP).B  -1 if they are equal, 0 if not. The routine removes the arguments
; Uses:  D0-D2, A0
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:2259-2337
;---------------------------------------------------------------------------------------------------
MATCHINGBLOCKS:
        LINK.W    A6,#-6
        MOVEM.L   D7/A2-A4,-(SP)
        MOVEA.L   8(A6),A3                      ; A3 = the frame of XFORMSTR2X
        MOVEA.L   $C(A6),A4
        MOVE.W    -s2xTextIdx(A3),-2(A6)        ; the index changes only if all characters are equal
        SF        $10(A6)                       ; the result
        MOVE.W    (A4),D7                       ; the index of the last character
        BLT.S     MATCHINGBLOCKS.out            ; no text
        LEA       wcaData(A4),A4
        MOVEA.L   IntlSpec,A2
        MOVEA.L   sVectMatchingSubstring(A2),A2
MATCHINGBLOCKS.eqLoop:
        CLR.W     -(SP)                         ; the next character
        MOVE.W    (A4)+,-(SP)
        PEA       -2(A6)
        MOVE.W    #1,-(SP)                      ; uppercase and lowercase are equal
        MOVE.L    A3,-(SP)
        JSR       (A2)
        MOVE.B    (SP)+,D0
        DBEQ      D7,MATCHINGBLOCKS.eqLoop
        BEQ.S     MATCHINGBLOCKS.out
        ST        $10(A6)
        MOVE.W    -2(A6),-s2xTextIdx(A3)
MATCHINGBLOCKS.out:
        MOVEM.L   (SP)+,D7/A2-A4
        MOVE.W    #8,D0
        BRA.W     STDUNLINK
