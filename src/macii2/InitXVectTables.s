; InitXVectTables.s
; Fills the tables for the interrupts, and the interrupt vectors
; $0004B6-$000532
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitXVectTables                                                                           $0004B6
;
; Fills the tables for the interrupts, and the interrupt vectors. VIA1 has level 1, VIA2 has level 2
; and the serial chip (SCC) has level 4. Each of these levels has a table with a routine for each
; source. First the code fills all entries with an RTS. This RTS clears no interrupt in the chip.
;
; Out:   none
; Uses:  D0, A0-A2
;---------------------------------------------------------------------------------------------------
InitXVectTables:
        LEA       Lvl1DT,A0
        LEA       LVL1RTS(PC),A1
        MOVEA.L   A0,A2
        MOVEQ     #$F,D0                        ; the 8 entries of Lvl1DT, then the 8 entries of Lvl2DT after it
InitXVectTables.fill:
        MOVE.L    A1,(A0)+
        DBF       D0,InitXVectTables.fill
        ; VIA1, level 1: the clock and the 60 Hz signal. InitADBVars adds the ADB Manager.
        LEA       OneSecInt(PC),A0
        MOVE.L    A0,(A2)+                      ; entry 0: one time each second, CA2
        LEA       VBLInt(PC),A0
        MOVE.L    A0,(A2)                       ; entry 1: the 60 Hz signal from VIA2, CA1
        ; The SCC, level 4: a change of an input signal. The name Lvl2DT comes from the machines
        ; where the SCC has level 2.
        LEA       Lvl2DT+4,A2                   ; entry 1: channel B
        LEA       ExtBInt(PC),A0
        MOVE.L    A0,(A2)
        LEA       ExtAInt(PC),A0
        MOVE.L    A0,$10(A2)                    ; entry 5: channel A
        ; ExtAInt and ExtBInt use one more table, with 4 entries. They call only the first and
        ; the third entry.
        LEA       ExtStsDT,A2
        LEA       LVL1RTS(PC),A0
        MOVE.L    A0,(A2)+
        MOVE.L    A0,(A2)+
        MOVE.L    A0,(A2)+
        MOVE.L    A0,(A2)
        ; VIA2, level 2: an RTS for each source, and then the routine for the slots.
        LEA       VIA2DT,A2
        MOVEQ     #7,D0                         ; 8 entries
InitXVectTables.fill2:
        MOVE.L    A0,(A2)+                      ; A0 = the RTS
        DBF       D0,InitXVectTables.fill2
        LEA       VIA2DT+4,A2                   ; entry 1: the slots, CA1
        LEA       SLOTINT(PC),A0
        MOVE.L    A0,(A2)
        ; The vectors of the processor.
        LEA       AutoInt1,A2
        LEA       IntHnd(PC),A0
        MOVE.L    A0,(A2)+                      ; level 1: VIA1
        LEA       VIA2INT(PC),A0
        MOVE.L    A0,(A2)+                      ; level 2: VIA2
        MOVE.L    A0,(A2)+                      ; level 3: no source has this level
        LEA       LVL2INT(PC),A0
        MOVE.L    A0,(A2)+                      ; level 4: the SCC
        LEA       SPURIOUS(PC),A0
        MOVE.L    A0,(A2)+                      ; level 5: no source has this level
        LEA       POWEROFF(PC),A0               ; the power switch
        MOVE.L    A0,(A2)+                      ; level 6
        RTS
