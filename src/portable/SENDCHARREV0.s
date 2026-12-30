; SENDCHARREV0.s
; Puts a character of 1 or 2 bytes at the end of a string. SENDCHARREV0 puts its last byte first
; $019BBE-$019BCC
;
; The start of CHARCOMP.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SENDCHARREV0                                                                              $019BBE
;
; Puts a character of 1 or 2 bytes at the end of a string, the last byte first. No instruction of
; the ROM calls it. The code continues in SENDCHAR0.
;
; In:    D0.W  the character
;        A0    the string, with its maximum in the first byte
;        A1    address of the index, a word
; Out:   D0.L  fFormatOK or fFormatOverflow
; Uses:  D0-D2
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:348-364
;---------------------------------------------------------------------------------------------------
SENDCHARREV0:
        ROR.W     #8,D0

;---------------------------------------------------------------------------------------------------
; SENDCHAR0                                                                                 $019BC0
;
; Puts a character of 1 or 2 bytes at the end of a string. SENDBYTE ignores the high byte if it is
; 0.
;
; In:    D0.W  the character
;        A0    the string, with its maximum in the first byte
;        A1    address of the index, a word
; Out:   D0.L  fFormatOK or fFormatOverflow
; Uses:  D0-D2
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:357-364
;---------------------------------------------------------------------------------------------------
SENDCHAR0:
        MOVE.W    D0,-(SP)
        MOVE.B    (SP),D0                       ; the high byte
        BSR.S     SENDBYTE                      ; if it has no space, the next byte has none too
        MOVE.W    (SP)+,D0
        BSR.S     SENDBYTE
        RTS
