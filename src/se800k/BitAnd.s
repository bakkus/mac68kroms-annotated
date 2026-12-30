; BitAnd.s
; Logical operations with long words: BitAnd, BitXor, BitOr and BitShift
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; BitAnd
;
; Gives the logical AND of 2 long words.
;
; In:    4(SP).L  value 2
;        8(SP).L  value 1
; Out:   (SP).L  the result
; Uses:  D0, A0
; Apple: QuickDraw/Classic/Util.m.a:67-76
;
;---------------------------------------------------------------------------------------------------
BitAnd:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D0
        AND.L     (SP)+,D0
        BRA.S     DONE_BitAnd

;---------------------------------------------------------------------------------------------------
; BitXor
;
; Gives the exclusive OR of 2 long words.
;
; In:    4(SP).L  value 2
;        8(SP).L  value 1
; Out:   (SP).L  the result
; Uses:  D0, D1, A0
; Apple: QuickDraw/Classic/Util.m.a:81-87
;---------------------------------------------------------------------------------------------------
BitXor:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D0
        MOVE.L    (SP)+,D1                      ; EOR cannot read memory, thus the value goes into a register
        EOR.L     D1,D0
        BRA.S     DONE_BitAnd

;---------------------------------------------------------------------------------------------------
; BitOr
;
; Gives the logical OR of 2 long words.
;
; In:    4(SP).L  value 2
;        8(SP).L  value 1
; Out:   (SP).L  the result
; Uses:  D0, A0
; Apple: QuickDraw/Classic/Util.m.a:92-97
;
;---------------------------------------------------------------------------------------------------
BitOr:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D0
        OR.L      (SP)+,D0
        BRA.S     DONE_BitAnd

;---------------------------------------------------------------------------------------------------
; BitShift
;
; Shifts a long word to the left or to the right. Zero bits go into the empty positions. The
; processor uses the count modulo 64, thus a count from 32 to 63 gives 0.
;
; In:    4(SP).W  the count: positive = left, negative = right
;        6(SP).L  the value
; Out:   (SP).L  the result
; Uses:  D0, D1, A0
; Apple: QuickDraw/Classic/Util.m.a:102-117
;---------------------------------------------------------------------------------------------------
BitShift:
        MOVEA.L   (SP)+,A0
        MOVE.W    (SP)+,D1
        BPL.S     BitShift.SHLEFT               ; positive: to the left
        NEG.W     D1
        MOVE.L    (SP)+,D0
        LSR.L     D1,D0
        BRA.S     DONE_BitAnd
BitShift.SHLEFT:
        MOVE.L    (SP)+,D0
        LSL.L     D1,D0
DONE_BitAnd:
        MOVE.L    D0,(SP)                       ; the end of BitAnd, BitXor, BitOr and BitShift
        JMP       (A0)
