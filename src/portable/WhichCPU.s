; WhichCPU.s
; Finds the type of the processor
; $0005B2-$0005F0
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; WhichCPU                                                                                  $0005B2
;
; Finds the type of the processor. It tries MOVEC with the cache register, which only a 68020 or a
; 68030 has. On a 68000 or a 68010 this causes an exception, and CPUProbeTrap continues. The
; processor of the Portable is a 68000: the result is 0.
;
; In:    SR    supervisor state
; Out:   D7.B  0 = 68000, 1 = 68010, 2 = 68020, 3 = 68030
; Uses:  D0, D7, A0, A1
; Apple: OS/StartMgr/StartInit.a:1955-2005 (the same task with a different method)
;---------------------------------------------------------------------------------------------------
WhichCPU:
        LEA       $0010,A1                      ; the vector for an illegal instruction
        MOVE.L    (A1),-(SP)                    ; keep the initial vector
        LEA       CPUProbeTrap(PC),A0
        MOVE.L    A0,(A1)
        MOVEA.L   SP,A0                         ; CPUProbeTrap goes back to this stack
        ; The exception frame of a 68000 has 6 bytes and ends at this word. The zero makes sure that
        ; CPUProbeTrap does not find $0010 there.
        CLR.W     -(SP)
        MOVEQ     #2,D7                         ; a 68020, if nothing below changes D7
        ; Bits 13, 11 and 8 of the cache register are only in the 68030. Bit 8 enables its data
        ; cache. A 68020 reads it as 0.
        MOVE.W    #$2909,D0                     ; clears the caches and enables them
        MOVEC     D0,CACR
        MOVEC     CACR,D0
        BCLR      #8,D0                         ; the data cache goes off again
        BEQ.S     CPUProbeEnd                   ; bit 8 is 0: a 68020
        MOVEC     D0,CACR                       ; a 68030, with only the instruction cache on
        MOVEQ     #3,D7
        BRA.S     CPUProbeEnd

;---------------------------------------------------------------------------------------------------
; CPUProbeTrap                                                                              $0005DE
;
; The second part of WhichCPU, for a processor without MOVEC or without the cache register. The
; frame of a 68010 is one word longer than that of a 68000: this word has the vector offset, $0010
; for an illegal instruction.
;
; In:    A0    the stack before the exception
;        A1    the address of the vector
;        6(SP).W  $0010 = 68010, 0 = 68000
; Out:   D7.B  1 = 68010, 0 = 68000
; Uses:  D7
; Name:  ours
;---------------------------------------------------------------------------------------------------
CPUProbeTrap:
        MOVEQ     #1,D7
        CMPI.W    #$10,6(SP)                    ; is there a vector offset after SR and PC?
        BEQ.S     CPUProbeEnd                   ; yes
        MOVEQ     #0,D7
CPUProbeEnd:
        MOVEA.L   A0,SP                         ; remove the frame and the zero
        MOVE.L    (SP)+,(A1)                    ; the initial vector
        RTS
