; SortPoints.s
; Sorts inversion points and drops pairs that cancel
; $0097EC-$0098D6
;
; SortPoints orders points by v, and by h when v is equal. CullPoints
; then drops each pair of equal points. Two changes at one place cancel,
; so a region keeps only the transitions that remain. CloseRgn and MapRgn
; sort and then cull. InsetRgn sorts after it swaps v with h, and does
; not cull.
;
; The quicksort does not call itself. A part still to be sorted is two
; addresses on the stack, the first point and the last. The first part
; is the whole list. A later part is saved only when it holds two points
; or more.
;
; Apple: QuickDraw/Classic/SortPoints.m.a

;---------------------------------------------------------------------------------------------------
; SortPoints                                                                                $0097EC
;
; Sorts a list of points by v, and by h when the v values are equal. A
; point is one long word, v then h. The quicksort keeps a part on the
; stack as two addresses, its first point and its last. The first part
; is the whole list. A part saved after that has two points or more.
;
; In:    sptBuf(A6)    the points
;        sptCount(A6)  how many
; Out:   the points are ordered. Both arguments are removed
; Uses:  D0-D2, A0, A1. D3, D4 and A2-A4 are restored
; Apple: QuickDraw/Classic/SortPoints.m.a
;---------------------------------------------------------------------------------------------------
SortPoints:
        LINK.W    A6,#0
        MOVEM.L   D3-D4/A2-A4,-(SP)
        MOVEA.L   sptBuf(A6),A3                 ; the first point
        MOVE.W    A3,D3
        ANDI.W    #3,D3                         ; the buffer need not be long-aligned
        CLR.L     D0                            ; the count is a word
        MOVE.W    sptCount(A6),D0
        BLE.W     SORTPOINTS_RIGHTOK_CONT       ; no points
        LSL.L     #$2,D0                        ; four bytes a point
        MOVEA.L   A3,A4
        ADDA.L    D0,A4
        SUBQ.W    #4,A4                         ; the last point
        MOVE.L    SP,D4                         ; no part is saved below this
        MOVEM.L   A3-A4,-(SP)                   ; the first part is the whole list
SORTPOINTS_LOOP:
        MOVEM.L   (SP)+,A3-A4                   ; first point and last point
SPLIT:
        MOVEA.L   A3,A1                         ; walks up from the first point
        MOVEA.L   A4,A2                         ; walks down from the last point
        MOVE.L    A3,D0
        ADD.L     A4,D0
        ROXR.L    #$1,D0                        ; half the sum. The carry comes back
        ANDI.W    #$FFFC,D0                     ; points are four bytes apart
        OR.W      D3,D0                         ; the alignment the buffer had
        MOVEA.L   D0,A0                         ; the middle point
        MOVE.W    h(A0),D1                      ; its h
        MOVE.W    v(A0),D2                      ; its v
SPLIT_RETRY:
        BRA.S     SPLIT_LOOP
SPLIT_NEXT:
        ADDQ.W    #4,A1
SPLIT_LOOP:
        CMP.W     v(A1),D2
        BGT.S     SPLIT_NEXT                    ; this v is smaller
        BLT.S     THREE                         ; this v is larger
        CMP.W     h(A1),D1
        BGT.S     SPLIT_NEXT                    ; the same v, and this h is smaller
THREE:
        BRA.S     SPLIT_LOOP_2
FOUR:
        SUBQ.W    #4,A2
SPLIT_LOOP_2:
        CMP.W     v(A2),D2
        BLT.S     FOUR                          ; this v is larger
        BGT.S     SPLIT_DONE_2                  ; this v is smaller
        CMP.W     h(A2),D1
        BLT.S     FOUR                          ; the same v, and this h is larger
SPLIT_DONE_2:
        CMPA.L    A2,A1
        BGT.S     SORTPOINTS_NOSWAP             ; the two walks have passed
        MOVE.L    (A1),D0
        MOVE.L    (A2),(A1)                     ; exchange the two points
        MOVE.L    D0,(A2)
        ADDQ.W    #4,A1
        SUBQ.W    #4,A2
SORTPOINTS_NOSWAP:
        CMPA.L    A2,A1
        BLS.S     SPLIT_RETRY                   ; A1 is not yet above A2
        CMPA.L    A4,A1
        BCC.W     SORTPOINTS_RIGHTOK            ; fewer than two points above
        MOVEM.L   A1/A4,-(SP)                   ; the upper part, for later
SORTPOINTS_RIGHTOK:
        MOVEA.L   A2,A4                         ; the lower part ends here
        CMPA.L    A4,A3
        BCS.S     SPLIT                         ; two points or more
        CMPA.L    D4,SP
        BNE.S     SORTPOINTS_LOOP               ; a part is still saved
SORTPOINTS_RIGHTOK_CONT:
        MOVEM.L   (SP)+,D3-D4/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP                         ; the points and the count
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; CullPoints                                                                                $009884
;
; Drops pairs of equal points from a sorted list. The two points of a
; pair are both removed. A point that differs from the next one stays,
; and so does a last point with nothing after it. The points that stay
; are packed to the start of the list, and the count is written back.
;
; In:    cptBuf(A6)    the points
;        cptCount(A6)  address of the count, a word
; Out:   the count is how many points remain. Both arguments are removed
; Uses:  A0. D0-D7 and A1-A5 are restored
; Apple: QuickDraw/Classic/SortPoints.m.a
;---------------------------------------------------------------------------------------------------
CullPoints:
        LINK.W    A6,#0
        MOVEM.L   D0-D7/A1-A5,-(SP)
        MOVEA.L   cptCount(A6),A0
        MOVE.W    (A0),D0                       ; the count
        BLE.W     CULLPOINTS_GOHOME             ; no points
        MOVEA.L   cptBuf(A6),A1                 ; read from here
        MOVEA.L   A1,A3
        EXT.L     D0                            ; the high half of D0 was untouched
        LSL.L     #$2,D0
        ADDA.L    D0,A3
        SUBQ.W    #4,A3                         ; the last point
        MOVE.L    A1,D5                         ; where the list starts
        MOVEA.L   A1,A2                         ; the points that stay are written here
        BRA.S     CULLPOINTS_WHILE1
CULLPOINTS_DELETE:
        ADDQ.W    #4,A1                         ; skip the matching point as well
        BRA.S     CULLPOINTS_WHILE1
CULLPOINTS_MORE1:
        MOVE.L    (A1)+,D0
        CMP.L     (A1),D0
        BEQ.S     CULLPOINTS_DELETE             ; the next point is the same
        MOVE.L    D0,(A2)+                      ; keep this one
CULLPOINTS_WHILE1:
        CMPA.L    A3,A1
        BLT.S     CULLPOINTS_MORE1              ; a point still has a neighbor
        BGT.S     CULLPOINTS_DONE               ; the skip passed the last point
        MOVE.L    (A1)+,(A2)+                   ; the last point has no partner
CULLPOINTS_DONE:
        MOVE.L    A2,D0
        SUB.L     D5,D0
        LSR.W     #2,D0                         ; how many points remain
        MOVEA.L   cptCount(A6),A0
        MOVE.W    D0,(A0)
CULLPOINTS_GOHOME:
        MOVEM.L   (SP)+,D0-D7/A1-A5
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP                         ; the points and the count
        JMP       (A0)
