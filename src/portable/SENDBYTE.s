; SENDBYTE.s
; Puts a byte at the end of a string
; $019BA8-$019BBE
;
; The start of CHARCOMP.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SENDBYTE                                                                                  $019BA8
;
; Puts a byte at the end of a string. It ignores a zero. The first byte of the string is not its
; length here, but the maximum: the last position is one less than this number.
;
; In:    D0.B  the byte
;        A0    the string
;        A1    address of the index for the byte, a word
; Out:   D0.L  fFormatOK or fFormatOverflow
;        (A1).W  the next index
; Uses:  D0-D2
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:325-345
;---------------------------------------------------------------------------------------------------
SENDBYTE:
        MOVE.B    D0,D1
        BEQ.S     SENDBYTE.SendOk
        MOVEQ     #fFormatOverflow,D0
        MOVE.W    (A1),D2
        CMP.B     (A0),D2
        BCC.S     SENDBYTE.SendExit
        MOVE.B    D1,0(A0,D2.W)
        ADDQ.W    #1,(A1)
SENDBYTE.SendOk:
        MOVEQ     #fFormatOK,D0
SENDBYTE.SendExit:
        RTS
