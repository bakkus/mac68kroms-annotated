; InitXVectTables.s
; Fills the tables for the interrupts, and the interrupt vectors
; $000396-$0003EE
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitXVectTables                                                                           $000396
;
; Fills the tables for the interrupts, and the interrupt vectors. The VIA has level 1 and the serial
; chip (SCC) has level 2. Each level has a table with a routine for each source. First the code
; fills all entries with an RTS. An RTS does not clear the interrupt in the chip. If the chip
; enables a source that has no routine, the interrupt comes again and again.
;
; Out:   none
; Uses:  D0, A0-A2
;---------------------------------------------------------------------------------------------------
InitXVectTables:
        LEA       Lvl1DT,A0
        LEA       LVL1RTS(PC),A1
        MOVEA.L   A0,A2
        MOVEQ     #$F,D0                        ; 8 entries for level 1, then 8 for level 2
InitXVectTables.fill:
        MOVE.L    A1,(A0)+
        DBF       D0,InitXVectTables.fill
        ; Level 1: the clock and the vertical retrace. InitADBVars adds the ADB Manager.
        LEA       OneSecInt(PC),A0
        MOVE.L    A0,(A2)+                      ; entry 0: one time each second, VIA CA2
        LEA       VBLInt(PC),A0
        MOVE.L    A0,(A2)                       ; entry 1: the vertical retrace, VIA CA1
        ; Level 2: a change of an input signal of the SCC.
        LEA       Lvl2DT+4,A2                   ; entry 1: channel B
        LEA       ExtBInt(PC),A0
        MOVE.L    A0,(A2)
        LEA       ExtAInt(PC),A0
        MOVE.L    A0,$10(A2)                    ; entry 5: channel A
        ; ExtAInt and ExtBInt use one more table, with 4 entries.
        LEA       ExtStsDT,A2
        LEA       LVL1RTS(PC),A0
        MOVE.L    A0,(A2)+
        MOVE.L    A0,(A2)+
        MOVE.L    A0,(A2)+
        MOVE.L    A0,(A2)
        ; The vectors of the processor.
        LEA       AutoInt1,A2
        LEA       IntHnd(PC),A0
        MOVE.L    A0,(A2)+
        LEA       LVL2INT(PC),A0
        MOVE.L    A0,(A2)+
        LEA       SPURIOUS(PC),A0               ; only an RTE
        MOVE.L    A0,(A2)                       ; level 3
        RTS
