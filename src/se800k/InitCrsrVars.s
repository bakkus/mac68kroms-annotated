; InitCrsrVars.s
; Clears the low-memory variables of the cursor, from $0800 to $08F1
;
; The start of MYROM.s also tells about this file, in the Mac II that of InitVidGlobals.s.

;---------------------------------------------------------------------------------------------------
; InitCrsrVars
;
; Clears the low-memory variables of the cursor, from $0800 to $08F1.
;
; Out:   none
; Uses:  A0, A1
; Apple: OS/StartMgr/StartInit.a:2882-2888
;---------------------------------------------------------------------------------------------------
InitCrsrVars:
        LEA       GrafBegin,A0
        LEA       GrafEnd,A1                    ; WWExist, the next variable, stays $FF
InitCrsrVars.ZeroLoop:
        CLR.W     (A0)+
        CMPA.L    A1,A0
        BCS.S     InitCrsrVars.ZeroLoop
        RTS
