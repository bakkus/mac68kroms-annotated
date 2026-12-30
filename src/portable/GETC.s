; GETC.s
; Reads the next character of the text into s2fChar
; $019E72-$019E8A
;
; The start of CHARCOMP.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GETC                                                                                      $019E72
;
; Reads the next character of the text into s2fChar.
;
; In:    A6    the frame of XSTR2FORM
; Out:   s2fChar of XSTR2FORM  the character, or 0 at the end of the text
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:951-977
;---------------------------------------------------------------------------------------------------
GETC:
        CLR.W     -(SP)
        PEA       -s2fInIdx(A6)
        MOVE.L    A6,-(SP)
        MOVEA.L   IntlSpec,A0
        MOVEA.L   sVectRetrieveChar(A0),A0
        JSR       (A0)
        MOVE.W    (SP)+,-s2fChar(A6)
        RTS
