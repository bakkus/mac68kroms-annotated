; MATCHSTRING.s
; Finds a text in an array of strings
; $018A02-$018A60
;
; The start of VALIDDATE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; MATCHSTRING                                                                               $018A02
;
; Finds a text in an array of strings. A text that is shorter than the string agrees with its start,
; if it has at least mstMinLen characters. For example, JAN finds JANUARY if this length is 3 or
; less.
;
; The routine gives the first string that agrees. All strings in the array have the same space: a
; length byte and the text.
;
; In:    8(A6).W    the number of strings
;        $A(A6).W   space for the text of a string
;        $C(A6).L   address of the array
;        $10(A6).W  the smallest length of an abbreviation
;        $12(A6).W  length of the text
;        $14(A6).L  address of the text
; Out:   $18(A6).W  the number of the string, from 1, or -1 = not found
; Uses:  D0, D1, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilDate.a:1910-1985
;---------------------------------------------------------------------------------------------------
MATCHSTRING:
        LINK.W    A6,#0
        MOVEM.L   D3-D5/A2-A4,-(SP)
        MOVEA.L   mstText(A6),A3
        MOVE.W    mstLen(A6),D3
        MOVEA.L   mstArray(A6),A4
        MOVE.W    mstSize(A6),D4
        MOVE.W    mstCount(A6),D5
        BRA.S     MATCHSTRING.EndLoop
MATCHSTRING.MainLoop:
        MOVEA.L   A3,A0
        MOVE.L    D3,D0
        MOVEQ     #0,D1
        MOVE.B    (A4)+,D1                      ; length of the string
        MOVEA.L   A4,A1                         ; its text
        CMP.W     D1,D0
        BGT.S     MATCHSTRING.NextString        ; the text is longer: no
        BEQ.S     MATCHSTRING.TryCompare        ; the same length
        CMP.W     mstMinLen(A6),D0
        BLT.S     MATCHSTRING.NextString        ; too short for an abbreviation
MATCHSTRING.TryCompare:
        SUBQ.W    #1,D0
        BLT.S     MATCHSTRING.NextString        ; an empty text finds nothing
MATCHSTRING.CompareLoop:
        CMPM.B    (A0)+,(A1)+
        DBNE      D0,MATCHSTRING.CompareLoop
        BEQ.S     MATCHSTRING.GotString         ; all bytes agree
MATCHSTRING.NextString:
        ADDA.W    D4,A4
MATCHSTRING.EndLoop:
        DBF       D5,MATCHSTRING.MainLoop
        BRA.S     MATCHSTRING.Exit              ; not found: D5 is -1
MATCHSTRING.GotString:
        SUB.W     mstCount(A6),D5               ; D5 = the number of strings after this one
        NEG.W     D5
MATCHSTRING.Exit:
        MOVE.W    D5,mstResult(A6)
        MOVEM.L   (SP)+,D3-D5/A2-A4
        MOVE.W    #$10,D0                       ; size of the arguments. This routine has no selector
        BRA.W     STDUNLINK
