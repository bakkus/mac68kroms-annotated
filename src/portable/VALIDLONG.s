; VALIDLONG.s
; Changes a string of digits into a number
; $01895A-$018996
;
; The start of VALIDDATE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; VALIDLONG                                                                                 $01895A
;
; Changes a string of digits into a number.
;
; The routine does not test the characters or the size. A number of 2^32 or more loses its high
; bits.
;
; In:    A0.L  the string
; Out:   D0.L  the number, or $80000000 for an empty string or a string of more than 127 characters.
;        The condition codes are those of this value
; Uses:  D0-D2, A0
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilDate.a:1735-1778
;---------------------------------------------------------------------------------------------------
VALIDLONG:
        MOVEM.L   D3-D4,-(SP)
        MOVE.L    #-$80000000,D0                ; the result for a wrong length
        MOVEQ     #0,D4
        MOVE.B    (A0)+,D4                      ; the length
        BLE.S     VALIDLONG.BailValid
        MOVEQ     #0,D1
        MOVE.B    (A0)+,D1
        SUBI.B    #'0',D1
        SUBQ.B    #1,D4
        MOVE.L    D1,D2                         ; D2 = the number
        BRA.S     VALIDLONG.FastEntry
        ; D2 = 10 * D2 + the digit.
VALIDLONG.FastPathLoop:
        ADD.L     D2,D2                         ; 2 * D2
        MOVE.L    D2,D3
        LSL.L     #2,D2                         ; 8 * D2
        ADD.L     D3,D2
        ADD.L     D1,D2
VALIDLONG.FastEntry:
        MOVE.B    (A0)+,D1                      ; after the last digit, it reads one character too many: no effect
        SUBI.B    #'0',D1
        DBF       D4,VALIDLONG.FastPathLoop
        MOVE.L    D2,D0
VALIDLONG.BailValid:
        TST.L     D0
        MOVEM.L   (SP)+,D3-D4
        RTS
