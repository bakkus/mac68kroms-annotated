; PenPat.s
; Sets the pattern of the pen
;
; The start of StdLine.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PenPat
;
; Sets the pattern of the pen.
;
; PROCEDURE PenPat(pat: Pattern)
;
; In:    4(SP).L  address of the 8 bytes of the pattern
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  A0, A1
; Apple: QuickDraw/Classic/Lines.m.a:369-382
;---------------------------------------------------------------------------------------------------
PenPat:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        LEA       pnPat(A0),A0
        MOVEA.L   4(SP),A1
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS
