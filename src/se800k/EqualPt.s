; EqualPt.s
; Tells if 2 points are equal
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; EqualPt
;
; Tells if 2 points are equal. One comparison of 32 bits compares the 2 coordinates.
;
; In:    4(SP).L  point 2
;        8(SP).L  point 1
; Out:   (SP).B  1 = equal, 0 = different
; Uses:  D0, A0
; Apple: QuickDraw/Classic/GrafAsm.m.a:568-580
;---------------------------------------------------------------------------------------------------
EqualPt:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D0
        CMP.L     (SP)+,D0
        SEQ       (SP)
        NEG.B     (SP)                          ; -1 becomes 1, the TRUE of Pascal
        JMP       (A0)
