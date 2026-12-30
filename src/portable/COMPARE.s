; COMPARE.s
; Compares a text with the start of a second text
; $0189EE-$018A02
;
; The start of VALIDDATE.s also tells about this file.
;
; FAULTS. COMPARE has a fault.

;---------------------------------------------------------------------------------------------------
; COMPARE                                                                                   $0189EE
;
; Compares a text with the start of a second text. No code of the ROM calls it: MATCHSTRING has its
; own loop.
;
; It has 2 faults. If the first text is not longer than the second one, the result is always 0,
; because no instruction uses the result of the loop. For a length of 0, the loop compares up to
; 65,536 bytes.
;
; In:    A0.L  the first text
;        A1.L  the second text
;        D0.W  length of the first text
;        D1.W  length of the second text
; Out:   D0.L  -1 if the first text is longer, 0 if not
; Uses:  D0, A0, A1
; Apple: Toolbox/ScriptMgr/ScriptMgrUtilDate.a:1863-1885
;---------------------------------------------------------------------------------------------------
COMPARE:
        CMP.W     D1,D0
        BGT.S     COMPARE.NotFound
        SUBQ.W    #1,D0
COMPARE.CompareLoop:
        CMPM.B    (A0)+,(A1)+
        DBNE      D0,COMPARE.CompareLoop
        MOVEQ     #0,D0                         ; also for different bytes: a fault
        BRA.S     COMPARE.Exit
COMPARE.NotFound:
        MOVEQ     #-1,D0
COMPARE.Exit:
        RTS
