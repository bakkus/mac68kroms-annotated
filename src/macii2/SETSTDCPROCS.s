; SETSTDCPROCS.s
; Fills a CQDProcs record, the list of drawing routines for a color port
; $01E6CC-$01E6EC
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SETSTDCPROCS                                                                              $01E6CC
;
; Fills a CQDProcs record, the list of drawing routines for a color port. The first 13 addresses are
; those of SetStdProcs. A color port has one more routine, for the codes of a picture that QuickDraw
; does not know. The 6 fields after it are not in use.
;
; In:    4(SP).L  the address of the CQDProcs record, 80 bytes
; Out:   the record. The routine removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw/GrafAsm.a:588-605
;---------------------------------------------------------------------------------------------------
SETSTDCPROCS:
        MOVE.L    4(SP),-(SP)
        JSR       ([$11A8.W,ZA0,ZA0.W])         ; _SetStdProcs
        MOVEA.L   (SP)+,A0
        MOVEA.L   (SP)+,A1
        ADDA.W    #opcodeProc,A1
        MOVE.L    JStdOpcode,(A1)+              ; _StdOpcodeProc, from the trap table in RAM
        MOVEQ     #5,D0                         ; newProc1 to newProc6 = 0
SETSTDCPROCS.NxtSpare:
        CLR.L     (A1)+
        DBF       D0,SETSTDCPROCS.NxtSpare
        JMP       (A0)
