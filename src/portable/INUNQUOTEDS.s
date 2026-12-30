; INUNQUOTEDS.s
; Gets the next character of the text of Str2Format and advances the index
; $019BEC-$019C5E
;
; The start of CHARCOMP.s also tells about this file.
;
; FAULTS. RETRIEVECHAR has faults.

;---------------------------------------------------------------------------------------------------
; RETRIEVECHAR                                                                              $019BEC
;
; Gets the next character of the text of Str2Format and advances the index. A character can have 1
; or 2 bytes. If a character is not complete, the result of Str2Format becomes fOutOfSynch, and the
; index stays. XSTR2FORM then reads the same place again, usually without an end.
;
; The test for the second byte compares the index and the length as bytes with a sign. In a text of
; more than 127 characters, a 2-byte character in the first 127 thus seems to be not complete.
;
; The number format routines call each other through vectors in the SMgrRecord. The frame of the
; caller is one of the arguments, because they use its variables.
;
; In:    8(SP).L  address of the index, a word
;        4(SP).L  the frame of XSTR2FORM
; Out:   12(SP).W  the character, or 0 at the end of the text or if it is not complete.
;        The routine removes the arguments
; Uses:  D0-D2, A0, A1
; Name:  RetrieveChar in Apple's source and map. There, InUnquoteds is an empty procedure before it
; Map:   RETRIEVECHAR and INUNQUOTEDS
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilNum.a:440-503
;---------------------------------------------------------------------------------------------------
RETRIEVECHAR:
INUNQUOTEDS:
        LINK.W    A6,#-2
        MOVEM.L   D7/A2-A4,-(SP)
        MOVEA.L   $C(A6),A3
        MOVEA.L   8(A6),A4
        CLR.W     $10(A6)                       ; the end of the text
        MOVEA.L   s2fIn(A4),A2
        CLR.W     D0
        MOVE.B    (A2),D0
        CMP.W     (A3),D0
        BLT.S     RETRIEVECHAR.out
        CLR.W     -(SP)
        PEA       1(A2)
        MOVE.W    (A3),D0                       ; the index starts at 1, that of CharByte at 0
        SUBQ.W    #1,D0
        MOVE.W    D0,-(SP)
        MOVE.L    #smSelCharByte,-(SP)
        _ScriptUtil
        MOVE.W    (SP)+,D7
        BNE.S     RETRIEVECHAR.twoByte
        MOVE.W    (A3),D0
        CLR.W     D1
        MOVE.B    0(A2,D0.W),D1
        MOVE.W    D1,$10(A6)
        ADDQ.W    #1,(A3)
        BRA.S     RETRIEVECHAR.out
RETRIEVECHAR.twoByte:
        BPL.S     RETRIEVECHAR.outOfSync        ; the last byte of a character: the index is incorrect
        MOVE.W    (A3),D0
        CMP.B     (A2),D0                       ; the second byte must also be in the text
        BGE.S     RETRIEVECHAR.outOfSync
        MOVE.B    0(A2,D0.W),$10(A6)
        MOVE.B    1(A2,D0.W),$11(A6)
        ADDQ.W    #2,(A3)
        BRA.S     RETRIEVECHAR.out
RETRIEVECHAR.outOfSync:
        MOVE.W    #fOutOfSynch,s2fResult(A4)
RETRIEVECHAR.out:
        MOVEM.L   (SP)+,D7/A2-A4
        MOVE.W    #8,D0
        BRA.W     STDUNLINK
