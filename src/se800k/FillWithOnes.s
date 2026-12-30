; FillWithOnes.s
; Fills memory with $FF. StartInit1 uses it for the low-memory variables
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; FillWithOnes
;
; Fills memory with $FF. StartInit1 uses it for the low-memory variables. In many of these
; variables, -1 shows that they have no value.
;
; In:    A0.L  the start
;        A1.L  the end. The length is a number of longs, and not 0
; Out:   A0.L  the end
; Uses:  D0, D1, A0
; Apple: OS/StartMgr/StartInit.a:2293-2298 (the same task with a different loop)
;---------------------------------------------------------------------------------------------------
FillWithOnes:
        MOVE.L    A1,D0
        SUB.L     A0,D0
        LSR.L     #2,D0                         ; the number of longs
        MOVEQ     #-1,D1
FillWithOnes.FillLoop:
        MOVE.L    D1,(A0)+
        SUBQ.L    #1,D0
        BNE.S     FillWithOnes.FillLoop
        RTS
