; EqualRgn.s
; Tells if two regions are the same
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; EqualRgn
;
; Tells if two regions are the same. It compares all their bytes. This is sufficient for regions
; that are not empty, because PackRgn always makes the same data for the same area. Two empty regions
; can have different bounds, for example after OffsetRgn. Then the result is FALSE.
;
; FUNCTION EqualRgn(rgnA, rgnB: RgnHandle): BOOLEAN
;
; In:    8(SP).L   rgnA
;        4(SP).L   rgnB
; Out:   12(SP).B  TRUE if the regions are the same
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:628-660
;---------------------------------------------------------------------------------------------------
EqualRgn:
        MOVEA.L   4(SP),A0                      ; rgnB
        MOVEA.L   8(SP),A1                      ; rgnA
        CMPA.L    A0,A1
        BEQ.S     EqualRgn.equal                ; the same handle
        MOVEA.L   (A0),A0
        MOVEA.L   (A1),A1
        ; The first long that the loop compares contains the 2 sizes. Thus different sizes always
        ; stop the loop, and one size is sufficient for the count.
        MOVE.W    (A0),D0                       ; rgnSize
        MOVE.W    D0,D1
        LSR.W     #2,D1                         ; number of longs
        SUBQ.W    #1,D1                         ; for DBNE
EqualRgn.nextLong:
        CMPM.L    (A0)+,(A1)+
        DBNE      D1,EqualRgn.nextLong
        BNE.S     EqualRgn.notEqual             ; a long is different
        ANDI.W    #3,D0                         ; number of bytes after the last long
        BEQ.S     EqualRgn.equal                ; none: all is equal
EqualRgn.nextByte:
        CMPM.B    (A0)+,(A1)+
        BNE.S     EqualRgn.notEqual
        SUBQ.W    #1,D0
        BNE.S     EqualRgn.nextByte
EqualRgn.equal:
        MOVEQ     #1,D0
        BRA.S     EqualRgn.result
EqualRgn.notEqual:
        MOVEQ     #0,D0
EqualRgn.result:
        MOVE.B    D0,$C(SP)
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP                         ; remove the arguments
        JMP       (A0)
