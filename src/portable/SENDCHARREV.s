; SENDCHARREV.s
; Puts a character at the end of a string. SENDCHARREV puts its last byte first
; $019BCC-$019BEC
;
; The start of CHARCOMP.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SENDCHARREV                                                                               $019BCC
;
; Puts a character at the end of a string, the last byte first. XFORMX2STR writes the digits in this
; order, and changes the order of the string at its end. The code continues in SENDCHAR.
;
; In:    12(SP).W  the character
;        8(SP).L  the string, with its maximum in the first byte
;        4(SP).L  address of the index, a word
; Out:   14(SP).W  fFormatOK or fFormatOverflow. The routine removes the arguments
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:366-379
;---------------------------------------------------------------------------------------------------
SENDCHARREV:
        MOVE.B    $C(SP),D0
        MOVE.B    $D(SP),$C(SP)
        MOVE.B    D0,$D(SP)

;---------------------------------------------------------------------------------------------------
; SENDCHAR                                                                                  $019BDA
;
; Puts a character at the end of a string: SENDCHAR0 with the arguments on the stack.
;
; In:    12(SP).W  the character
;        8(SP).L  the string, with its maximum in the first byte
;        4(SP).L  address of the index, a word
; Out:   14(SP).W  fFormatOK or fFormatOverflow. The routine removes the arguments
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:385-396
;---------------------------------------------------------------------------------------------------
SENDCHAR:
        MOVE.L    (SP)+,D2
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0
        MOVE.W    (SP)+,D0
        MOVE.L    D2,-(SP)
        BSR.S     SENDCHAR0
        MOVE.W    D0,4(SP)
        RTS
