; BLOCK2STRING.s
; Makes a string from a field of characters: up to the length of the field, or up to a character 0
; $018996-$0189EE
;
; The start of VALIDDATE.s also tells about this file.
;
; FAULTS. BLOCK2STRING has a fault.

;---------------------------------------------------------------------------------------------------
; BLOCK2STRING                                                                              $018996
;
; Makes a string from a field of characters: up to the length of the field, or up to a character 0.
; The routine can remove the spaces at the start. The string then gets only capital letters.
;
; There is a fault. If all characters of the field are spaces, and also the character after the
; field, the stack has one address too many. The routine then returns to the value of D3 of the
; caller, which is not the address of code. The length 0 goes to the incorrect byte.
;
; In:    A0.L  the field
;        A1.L  the string for the result
;        D0.L  length of the field. 0 or less gives an empty string, and more than 255 is 255
;        D1.B  not 0 = remove the spaces at the start
;        D2.B  a second character that is also a space
; Out:   the string
;        D0    the result of _UpperText: 0, or $FF40 if there is no 'itl2' with tables
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilDate.a:1792-1851
;---------------------------------------------------------------------------------------------------
BLOCK2STRING:
        MOVE.L    D3,-(SP)
        MOVE.L    A1,-(SP)                      ; for the call of _UpperText
        MOVE.B    D2,D3                         ; D3 = the second space
        MOVE.B    D1,D2
        MOVEQ     #0,D1
        TST.L     D0
        BLE.S     BLOCK2STRING.QuickExit        ; empty
        NOT.B     D1                            ; D1 = 255
        CMP.L     D1,D0
        BLE.S     BLOCK2STRING.NoPin
        MOVE.L    D1,D0
BLOCK2STRING.NoPin:
        MOVE.L    A1,-(SP)                      ; the address of the length byte
        MOVE.L    D0,D1                         ; D1 = the length of the string
        ADDQ.L    #1,A1
        TST.B     D2                            ; does the caller want the spaces?
        BEQ.S     BLOCK2STRING.CopySpaces
        BRA.S     BLOCK2STRING.DiscardSpaces
        ; Find the first character that is not a space.
BLOCK2STRING.DSLoopStart:
        SUBQ.B    #1,D1
BLOCK2STRING.DiscardSpaces:
        MOVE.B    (A0)+,D2
        CMPI.B    #$20,D2                       ; a space
        BEQ.S     BLOCK2STRING.isSpace
        CMP.B     D3,D2
BLOCK2STRING.isSpace:
        DBNE      D0,BLOCK2STRING.DSLoopStart
        BEQ.S     BLOCK2STRING.QuickExit        ; only spaces. The address on the stack stays there: a fault
        TST.B     D2                            ; a character 0 does not end the string here
        BNE.S     BLOCK2STRING.LoopEnd
        ; Copy up to the end or to a character 0.
BLOCK2STRING.CopySpaces:
        MOVE.B    (A0)+,D2
        BRA.S     BLOCK2STRING.LoopEnd
BLOCK2STRING.CopyBytes:
        MOVE.B    D2,(A1)+
        MOVE.B    (A0)+,D2
BLOCK2STRING.LoopEnd:
        DBEQ      D0,BLOCK2STRING.CopyBytes
        BNE.S     BLOCK2STRING.SkipZero         ; the end of the field
        SUB.B     D0,D1                         ; - the characters that are not in the string
BLOCK2STRING.SkipZero:
        MOVEA.L   (SP)+,A1
BLOCK2STRING.QuickExit:
        MOVE.B    D1,(A1)                       ; the length
        ; Change the string to capital letters.
        MOVEA.L   (SP)+,A0
        MOVEQ     #0,D0
        MOVE.B    (A0)+,D0                      ; the length
        _UpperText
        MOVE.L    (SP)+,D3                      ; D3 of the caller
        RTS
