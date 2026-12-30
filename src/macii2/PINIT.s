; PINIT.s
; Corrects a coordinate after a subtraction with overflow
; $01D312-$01D328
;
; The start of StdRect.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PINIT                                                                                     $01D312
;
; Corrects a coordinate after a subtraction with overflow. The coordinate becomes 32766 or -32766,
; on the side of the correct result.
;
; After an overflow the sign is the opposite of the correct sign. Thus a negative word becomes
; 32766.
;
; In:    A0.L  the address after the coordinate
; Out:   the coordinate
; Uses:  no registers
; Apple: QuickDraw/Rects.a:370-380
; Map:   PINIT
;---------------------------------------------------------------------------------------------------
PINIT:
        TST.W     -2(A0)
        BPL.S     PINIT.SETNEG                  ; the correct result is negative
        MOVE.W    #$7FFE,-2(A0)
        RTS
PINIT.SETNEG:
        MOVE.W    #-$7FFE,-2(A0)                ; the largest negative number
        RTS
