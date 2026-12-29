; SetStdProcs.s
; Fills a QDProcs record with the standard drawing routines
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SetStdProcs
;
; Fills a QDProcs record with the standard drawing routines. A program then changes some of them and
; puts the record into grafProcs of its port. The addresses come from the trap table in RAM. Thus
; the record also gets the patches that the table contains at that time.
;
; In:    4(SP).L  the address of the QDProcs record, 52 bytes
; Out:   none. The routine removes the argument
; Uses:  A0, A1
; Apple: QuickDraw/Classic/GrafAsm.m.a:267-287
;---------------------------------------------------------------------------------------------------
SetStdProcs:
        MOVEA.L   (SP)+,A0
        MOVEA.L   (SP)+,A1
        MOVE.L    JStdText,(A1)+
        MOVE.L    JStdLine,(A1)+
        MOVE.L    JStdRect,(A1)+
        MOVE.L    JStdRRect,(A1)+
        MOVE.L    JStdOval,(A1)+
        MOVE.L    JStdArc,(A1)+
        MOVE.L    JStdPoly,(A1)+
        MOVE.L    JStdRgn,(A1)+
        MOVE.L    JStdBits,(A1)+
        MOVE.L    JStdComment,(A1)+
        MOVE.L    JStdTxMeas,(A1)+
        MOVE.L    JStdGetPic,(A1)+
        MOVE.L    JStdPutPic,(A1)+
        JMP       (A0)
