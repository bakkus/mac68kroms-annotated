; SectScan.s
; Operations with 2 rows: SectScan, DiffScan and UnionScan
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SectScan
;
; Calculates the intersection of two rows. One loop does the work for the 3 entries SectScan,
; DiffScan and UnionScan, and only the states at the start are different.
;
; The loop always calculates an AND of A and B. "A minus B" is A AND (NOT B), thus DiffScan starts
; with the state of B inverted. The union is NOT ((NOT A) AND (NOT B)), thus UnionScan starts with
; the two states inverted. The last NOT is not necessary, because the row only contains the
; positions of the changes.
;
; In:    A0  row of A: sorted h values with $7FFF at the end
;        A1  row of B
;        A2  destination
; Out:   A2  after the end mark of the result
; Uses:  D0-D3, A0-A2
; Apple: QuickDraw/Classic/RgnOp.m.a:323-376
;---------------------------------------------------------------------------------------------------
SectScan:
        CLR.W     D2                            ; D2 = state of A: not in the region
        CLR.W     D3                            ; D3 = state of B: not in the region
        BRA.S     MergeScans

;---------------------------------------------------------------------------------------------------
; DiffScan
;
; Calculates "A minus B" for two rows. It is the intersection of A with the inverse of B.
;
; In:    the same as SectScan
; Out:   A2  after the end mark of the result
; Uses:  D0-D3, A0-A2
; Apple: QuickDraw/Classic/RgnOp.m.a:343-344
;---------------------------------------------------------------------------------------------------
DiffScan:
        CLR.W     D2                            ; A: not in the region
        BRA.S     NotBScan

;---------------------------------------------------------------------------------------------------
; UnionScan
;
; Calculates the union of two rows. See SectScan for the method.
;
; In:    the same as SectScan
; Out:   A2  after the end mark of the result
; Uses:  D0-D3, A0-A2
; Apple: QuickDraw/Classic/RgnOp.m.a:345-376
;---------------------------------------------------------------------------------------------------
UnionScan:
        MOVEQ     #-1,D2                        ; A inverted
NotBScan:
        ; In QuickDraw 1984 this is UNION2 (RgnOp.a:319).
        MOVEQ     #-1,D3                        ; B inverted
MergeScans:
        MOVE.W    (A0)+,D0                      ; next h of A
        MOVE.W    (A1)+,D1                      ; next h of B
UnionScan.NEXT:
        CMP.W     D1,D0
        BLT.S     UnionScan.ALESS               ; A changes first
        BGT.S     UnionScan.BLESS               ; B changes first
        ; A and B change at the same h. The result changes only if the two states are equal: (0,0)
        ; becomes (1,1), or the reverse.
        CMPI.W    #$7FFF,D0
        BEQ.S     UnionScan.end                 ; the two rows are at their end
        CMP.W     D3,D2
        BNE.S     UnionScan.SKIP0
        MOVE.W    D0,(A2)+
UnionScan.SKIP0:
        MOVE.W    (A0)+,D0                      ; the next point of A and of B
        NOT.W     D2                            ; new state of A
        MOVE.W    (A1)+,D1
        NOT.W     D3                            ; new state of B
        BRA.S     UnionScan.NEXT
        ; Only A changes. The result changes if the state of B is 1.
UnionScan.ALESS:
        TST.W     D3
        BEQ.S     UnionScan.SKIP1
        MOVE.W    D0,(A2)+
UnionScan.SKIP1:
        MOVE.W    (A0)+,D0                      ; the next point of A
        NOT.W     D2
        BRA.S     UnionScan.NEXT
        ; Only B changes. The result changes if the state of A is 1.
UnionScan.BLESS:
        TST.W     D2
        BEQ.S     UnionScan.SKIP2
        MOVE.W    D1,(A2)+
UnionScan.SKIP2:
        MOVE.W    (A1)+,D1                      ; the next point of B
        NOT.W     D3
        BRA.S     UnionScan.NEXT
UnionScan.end:
        MOVE.W    #$7FFF,(A2)+                  ; end mark
        RTS
