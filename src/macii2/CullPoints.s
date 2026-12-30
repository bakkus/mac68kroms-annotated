; CullPoints.s
; Removes pairs of equal points from a sorted list
; $0251C0-$02520E
;
; The start of DrawArc.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; CullPoints                                                                                $0251C0
;
; Removes pairs of equal points from a sorted list. Two changes at the same position have no effect
; on a region.
;
; PROCEDURE CullPoints(ptBuf: Ptr; VAR ptCount: INTEGER)
;
; In:    8(SP).L  address of the points
;        4(SP).L  address of the number of points, a word
; Out:   the new number of points
; Uses:  A0
; Apple: QuickDraw/Classic/SortPoints.m.a:142-187
;---------------------------------------------------------------------------------------------------
CullPoints:
        LINK.W    A6,#0
        MOVEM.L   D0-D7/A1-A5,-(SP)
        MOVEA.L   cptCount(A6),A0
        MOVE.W    (A0),D0                       ; number of points
        BLE.S     CullPoints.GOHOME             ; no points
        MOVEA.L   cptBuf(A6),A1                 ; A1 = source
        MOVEA.L   A1,A3
        EXT.L     D0
        LSL.L     #2,D0
        ADDA.L    D0,A3
        SUBQ.W    #4,A3                         ; A3 = last point
        MOVE.L    A1,D5                         ; start of the list
        MOVEA.L   A1,A2                         ; A2 = destination
        BRA.S     CullPoints.WHILE1
CullPoints.DELETE:
        ADDQ.W    #4,A1                         ; the second point of the pair
        BRA.S     CullPoints.WHILE1
CullPoints.MORE1:
        MOVE.L    (A1)+,D0                      ; the next point
        CMP.L     (A1),D0                       ; equal to the next point?
        BEQ.S     CullPoints.DELETE
        MOVE.L    D0,(A2)+                      ; no: keep it
CullPoints.WHILE1:
        CMPA.L    A3,A1                         ; is this the last point?
        BLT.S     CullPoints.MORE1
        BGT.S     CullPoints.done               ; no point remains
        MOVE.L    (A1)+,(A2)+                   ; the last point has no partner: keep it
CullPoints.done:
        MOVE.L    A2,D0
        SUB.L     D5,D0
        LSR.W     #2,D0                         ; number of points that remain
        MOVEA.L   cptCount(A6),A0
        MOVE.W    D0,(A0)
CullPoints.GOHOME:
        MOVEM.L   (SP)+,D0-D7/A1-A5
        UNLK      A6
        RTD       #8
