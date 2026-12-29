; WhichCPU.s
; Finds the type of the processor
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; WhichCPU
;
; Finds the type of the processor. It tries an instruction that only a 68020 or a newer processor
; has. On the other processors this causes an illegal-instruction exception, and CPUProbeTrap
; continues. CPUProbeTrap looks at the exception frame: the frame of a 68010 is one word longer. In
; the Mac II the result is 2, and the instruction cache is on after this routine.
;
; In:    SR    supervisor state
; Out:   D7.B  0 = 68000, 1 = 68010, 2 = 68020 or newer
; Uses:  D0, D1, D7, A0, A1
; Apple: OS/StartMgr/StartInit.a:1994-2005 (the same task with a different method)
;---------------------------------------------------------------------------------------------------
WhichCPU:
        LEA       $0010,A1                      ; the vector for an illegal instruction
        MOVE.L    (A1),-(SP)                    ; keep the initial vector
        LEA       CPUProbeTrap(PC),A0
        MOVE.L    A0,(A1)
        MOVEA.L   SP,A0                         ; CPUProbeTrap goes back to this stack
        ; The frame of a 68000 ends at this word. The zero makes sure that CPUProbeTrap does not
        ; find $0010 there.
        CLR.W     -(SP)
        MOVEQ     #2,D1
        MOVEQ     #1,D0                         ; the bit that enables the cache of a 68020
        MOVEC     D0,CACR                       ; 68000 and 68010: exception, to CPUProbeTrap
        BRA.S     WhichCPUExit                  ; no exception: 68020 or newer

;---------------------------------------------------------------------------------------------------
; CPUProbeTrap
;
; The exception routine of WhichCPU. It does not use RTE. It discards the exception frame and
; returns to the caller of WhichCPU.
;
; In:    A0.L  the stack of WhichCPU, with the initial vector on it
;        A1.L  $10, the address of the vector
; Out:   D7.B  0 = 68000, 1 = 68010
; Uses:  D1, D7
; Name:  ours
;---------------------------------------------------------------------------------------------------
CPUProbeTrap:
        MOVEQ     #1,D1
        ; The frame of a 68000 is SR and PC, 6 bytes. A 68010 also puts the offset of the vector on
        ; the stack, $0010, at 6(SP).
        CMPI.W    #$10,6(SP)
        BEQ.S     WhichCPUExit                  ; 68010
        MOVEQ     #0,D1
WhichCPUExit:
        MOVEA.L   A0,SP                         ; discards the exception frame
        MOVE.L    (SP)+,(A1)                    ; the initial vector
        MOVE.B    D1,D7
        RTS
