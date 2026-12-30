; RgnOp.s
; Region union, intersection, difference, and xor
; $00954E-$0097EC
;
; RgnOp builds the inversion points of two regions. The operation is
; 0 intersection, 2 difference, 4 union, 6 exclusive or, or 8 inset.
; Each point is v then h, and PackRgn is what stores the list into a
; region. A rectangle has no points of its own, so EXPAND writes the
; top row and the bottom row before the scan begins.
;
; A source row remembers the horizontal coordinates where the region
; enters and leaves. XorScan folds the next row of the region into that
; list. At each v where A or B changes, one scan routine makes the
; result row, and the coordinates that differ from the previous result
; are the points written out. The buffer grows by 256 bytes when the
; caller allows it.
;
; Apple: QuickDraw/Classic/RgnOp.m.a

;---------------------------------------------------------------------------------------------------
; RgnOp                                                                                     $00954E
;
; Builds the inversion points of an intersection, a difference, a
; union, an exclusive or, or an inset. The points are v then h.
; PackRgn stores them into a region. A rectangle is expanded into
; its top and bottom rows, so the rest of the routine only walks
; point lists.
;
; Each source keeps the h values where its current row enters and
; leaves. At every v where A or B changes, the scan routine makes
; the result row, and the h values that differ from the previous
; result row are the points that get written. The buffer grows by
; 256 bytes when the caller allows it and the row does not fit.
;
; In:    $18(A6)  region A
;        $14(A6)  region B. Inset leaves it unread
;        $10(A6)  handle of the point buffer
;        $E(A6)   size of the buffer, in bytes
;        $C(A6)   0 intersection, 2 A minus B, 4 union, 6 exclusive or,
;                 8 inset of A
;        $A(A6)   the inset distance. Positive makes the region smaller
;        8(A6).B  nonzero when the buffer may grow
; Out:   $1C(A6)  the number of points. The other arguments are removed.
;        A full heap stops in SetHSize with system error 25
; Uses:  D0-D2, A0, A1. D3-D7 and A2-A4 are restored
; Apple: QuickDraw/Classic/RgnOp.m.a
;---------------------------------------------------------------------------------------------------
RgnOp:
        LINK.W    A6,#-$232
        MOVEM.L   D3-D7/A2-A4,-(SP)
        LEA       -$22E(A6),A2                  ; a rectangle is expanded here
        LEA       $18(A6),A0                    ; region A
        BSR.W     EXPAND
        MOVEA.L   A0,A3                         ; A's points
        LEA       $14(A6),A0                    ; region B
        BSR.W     EXPAND
        MOVEA.L   A0,A4                         ; B's points
        LEA       SectScan(PC),A0
        MOVE.W    $C(A6),D0
        BEQ.S     CASEOK                        ; intersection
        LEA       DiffScan(PC),A0
        SUBQ.W    #2,D0
        BEQ.S     CASEOK                        ; difference, A minus B
        LEA       UnionScan(PC),A0
        SUBQ.W    #2,D0
        BEQ.S     CASEOK                        ; union
        LEA       XORSCAN_TRAMP(PC),A0
        SUBQ.W    #2,D0
        BEQ.S     CASEOK                        ; exclusive or
        LEA       InsetScan(PC),A0              ; inset. Any other operation reaches here too
CASEOK:
        MOVE.L    A0,-$232(A6)                  ; the scan routine
        MOVEA.L   $10(A6),A0                    ; the buffer handle
        MOVEA.L   (A0),A0
        MOVE.L    A0,-$1FE(A6)                  ; the next point is written here
        ANDI.W    #$FFF8,$E(A6)                 ; two points are 8 bytes
        ADDA.W    $E(A6),A0
        MOVE.L    A0,-$202(A6)                  ; the first byte past the buffer
        LEA       -$64(A6),A0
        MOVE.L    A0,D4
        MOVE.W    #$7FFF,(A0)                   ; A's row is empty
        LEA       -$C8(A6),A0
        MOVE.L    A0,D5
        MOVE.W    #$7FFF,(A0)                   ; B's row is empty
        LEA       -$12C(A6),A0
        MOVE.L    A0,D6
        MOVE.W    #$7FFF,(A0)                   ; the previous result is empty
        LEA       -$190(A6),A0
        MOVE.L    A0,D7                         ; the scratch row
        MOVE.W    (A3)+,-$1F6(A6)               ; A's next v
        MOVE.W    (A4)+,-$1F8(A6)               ; B's next v
        CMPI.W    #8,$C(A6)
        BNE.S     RGNOP_NXTVERT
        MOVE.W    #$7FFF,-$1F8(A6)              ; inset uses A alone, so B never arrives
RGNOP_NXTVERT:
        MOVE.W    -$1F6(A6),D0
        CMP.W     -$1F8(A6),D0
        BEQ.S     BOTH
        BGT.S     UPDATEB                       ; B changes first
        BSR.W     UPDATEA                       ; A changes first
        BRA.S     CALC
BOTH:
        CMPI.W    #$7FFF,D0                     ; both lists end on $7FFF
        BEQ.W     RGNOP_DONE
        BSR.W     UPDATEA
UPDATEB:
        BSR.W     UPDATEA_CONT
CALC:
        MOVEA.L   D4,A0
        MOVEA.L   D5,A1
        MOVEA.L   D7,A2
        MOVE.W    $A(A6),D2                     ; the inset distance. The other scans leave it unread
        PEA       CALC_CONT(PC)                 ; the scan returns to CALC_CONT
        MOVE.L    -$232(A6),-(SP)
        RTS                                     ; call the routine just pushed
CALC_CONT:
        MOVEA.L   D7,A0
        MOVEA.L   D6,A1
        LEA       -$1F4(A6),A2
        JSR       XORSCAN_TRAMP(PC)             ; h values that differ from the previous row
        EXG       D7,D6                         ; this row becomes the previous row
        LEA       -$1F4(A6),A0
        MOVEA.L   -$1FE(A6),A1
        MOVEA.L   -$202(A6),A2
        MOVE.L    -$1FA(A6),D0                  ; v in the high word
        BRA.S     CALC_CONT_3
CALC_CONT_2:
        MOVE.W    (A0)+,D0                      ; h
        MOVE.L    D0,(A1)+                      ; a point, v then h
        MOVE.W    (A0)+,D0
        MOVE.L    D0,(A1)+
CALC_CONT_3:
        CMPA.L    A2,A1
        BCS.W     OUTTEST_NO                    ; room for two points
        TST.B     8(A6)
        BEQ.W     RGNOP_SAVE                    ; full, and the buffer must not grow
        MOVE.L    A0,D1                         ; the transitions, across SetHSize
        MOVEA.L   $18(A6),A0
        SUBA.L    (A0),A3                       ; A's pointer, as an offset
        MOVEA.L   $14(A6),A0
        SUBA.L    (A0),A4                       ; B's pointer, as an offset
        MOVEA.L   $10(A6),A0
        SUBA.L    (A0),A1                       ; the write pointer, as an offset
        SUBA.L    (A0),A2                       ; the limit, as an offset
        ADDA.W    #$0100,A2                     ; 256 more bytes
        MOVEM.L   D0-D7/A0-A2,-(SP)             ; A3 and A4 stay offsets. SetHSize leaves them
        MOVE.L    A0,-(SP)
        MOVE.W    A2,-(SP)                      ; the new size
        JSR       SetHSize(PC)
        MOVEM.L   (SP)+,D0-D7/A0-A2
        MOVEA.L   $18(A6),A0
        ADDA.L    (A0),A3                       ; the blocks may have moved
        MOVEA.L   $14(A6),A0
        ADDA.L    (A0),A4
        MOVEA.L   $10(A6),A0
        ADDA.L    (A0),A1
        ADDA.L    (A0),A2
        MOVE.L    A2,-$202(A6)                  ; the new end
        MOVEA.L   D1,A0
OUTTEST_NO:
        CMPI.W    #$7FFF,(A0)
        BNE.S     CALC_CONT_2                   ; another pair
        MOVE.L    A1,-$1FE(A6)                  ; the row is stored
        BRA.W     RGNOP_NXTVERT

;---------------------------------------------------------------------------------------------------
; UPDATEA                                                                                   $0096A8
;
; Folds A's next row into A's accumulated row. The new h list and
; the old row are merged by XorScan, and the two buffers trade
; places. The v of this row is the v the points will carry.
;
; In:    A3     A's points, at the h list of this row
;        D4     A's accumulated row
;        D7     the scratch row
; Out:   D4 holds the merged row. A3 has been advanced past the next v
; Uses:  D0, D1, A0-A2
; Apple: QuickDraw/Classic/RgnOp.m.a
;---------------------------------------------------------------------------------------------------
UPDATEA:
        MOVE.W    -$1F6(A6),-$1FA(A6)           ; the v of the points about to be written
        MOVEA.L   A3,A0
        MOVEA.L   D4,A1
        MOVEA.L   D7,A2
        JSR       XORSCAN_TRAMP(PC)             ; fold this row into the accumulated row
        MOVEA.L   A0,A3
        MOVE.W    (A3)+,-$1F6(A6)               ; A's next v
        EXG       D4,D7                         ; the row just written is now A's row
        RTS

;---------------------------------------------------------------------------------------------------
; UPDATEA_CONT                                                                              $0096C2
;
; The same fold for region B. D5 is B's accumulated row.
;
; In:    A4     B's points, at the h list of this row
;        D5     B's accumulated row
;        D7     the scratch row
; Out:   D5 holds the merged row. A4 has been advanced past the next v
; Uses:  D0, D1, A0-A2
; Apple: QuickDraw/Classic/RgnOp.m.a
;---------------------------------------------------------------------------------------------------
UPDATEA_CONT:
        MOVE.W    -$1F8(A6),-$1FA(A6)           ; the v of the points about to be written
        MOVEA.L   A4,A0
        MOVEA.L   D5,A1
        MOVEA.L   D7,A2
        JSR       XORSCAN_TRAMP(PC)             ; fold this row into B's accumulated row
        MOVEA.L   A0,A4
        MOVE.W    (A4)+,-$1F8(A6)               ; B's next v
        EXG       D7,D5                         ; the row just written is now B's row
        RTS

;---------------------------------------------------------------------------------------------------
; EXPAND                                                                                    $0096DC
;
; Returns the inversion points of one region. A region that already
; has points returns rgnData. A rectangle is written as two rows,
; the top and the bottom, into the buffer at A2. The caller's slot
; then points at that buffer instead of the handle, so the later
; offset arithmetic treats the buffer as the block.
;
; In:    A0     pointer to the region handle
;        A2     buffer for a rectangle's points
; Out:   A0     the first point. A2 is past the bytes a rectangle used
; Uses:  A1
; Apple: QuickDraw/Classic/RgnOp.m.a
;---------------------------------------------------------------------------------------------------
EXPAND:
        MOVEA.L   (A0),A1
        MOVEA.L   (A1),A1
        CMPI.W    #rgnData,rgnSize(A1)
        BNE.S     EXPAND_DONE                   ; it already has points
        MOVE.L    A2,(A0)                       ; this buffer stands in for the handle
        LEA       -6(A2),A0                     ; rgnData of this base is the first point
        MOVE.L    A0,(A2)+
        MOVE.L    rgnBBox(A1),(A2)+             ; top, then left
        MOVE.W    rgnBBox+right(A1),(A2)+
        MOVE.W    #$7FFF,(A2)+                  ; end of the top row
        MOVE.W    rgnBBox+bottom(A1),(A2)+
        MOVE.W    rgnBBox+left(A1),(A2)+
        MOVE.W    rgnBBox+right(A1),(A2)+
        MOVE.W    #$7FFF,(A2)+                  ; end of the bottom row
        MOVE.W    #$7FFF,(A2)+                  ; end of the list
        MOVEA.L   A0,A1
EXPAND_DONE:
        LEA       rgnData(A1),A0                ; the first point
        RTS
RGNOP_SAVE:
        MOVE.L    A1,-$1FE(A6)
RGNOP_DONE:
        MOVE.L    -$1FE(A6),D0
        MOVEA.L   $10(A6),A0
        SUB.L     (A0),D0                       ; bytes written
        LSR.W     #2,D0                         ; four bytes a point
        MOVE.W    D0,$1C(A6)                    ; the count, above the arguments
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$0014,SP                     ; the arguments. The count stays
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; XorScan                                                                                   $009738
;
; Merges two sorted h lists into the values that occur in one list
; and not in both. An equal value is dropped. $7FFF ends both lists
; and the result. Callers enter at XORSCAN_TRAMP, and the equal
; case falls into the reload.
;
; In:    A0     the first list
;        A1     the second list
;        A2     where the result is written
; Out:   A0 and A1 are past the ending $7FFF. A2 is past the one written
; Uses:  D0, D1
; Apple: QuickDraw/Classic/RgnOp.m.a
;---------------------------------------------------------------------------------------------------
XORSCAN_TRAMP:
        BRA.S     XorScan                       ; the equal case falls into the reload below
EQUAL:
        CMPI.W    #$7FFF,D0
        BEQ.S     OUTOK2_EXIT                   ; both lists are finished
XorScan:
        MOVE.W    (A0)+,D0
        MOVE.W    (A1)+,D1
INSETSCAN_NEXT:
        CMP.W     D1,D0
        BEQ.S     EQUAL                         ; in both lists: drop it
        BLT.S     INSETSCAN_ALESS               ; only in the first list
        MOVE.W    D1,(A2)+                      ; only in the second list
        MOVE.W    (A1)+,D1
        BRA.S     INSETSCAN_NEXT
INSETSCAN_ALESS:
        MOVE.W    D0,(A2)+
        MOVE.W    (A0)+,D0
        BRA.S     INSETSCAN_NEXT
OUTOK2_EXIT:
        MOVE.W    #$7FFF,(A2)+                  ; end of the merged list
        RTS

;---------------------------------------------------------------------------------------------------
; SectScan                                                                                  $00975C
;
; Walks the two accumulated rows and writes the result row. D2 and
; D3 are $FFFF while that region counts as inside, and a transition
; is written only when it changes the result. SectScan starts with
; both outside. The same walk does the difference and the union;
; only the starting flags differ. $7FFF ends the row.
;
; In:    A0     A's accumulated row
;        A1     B's accumulated row
;        A2     where the result row is written
; Out:   A2 is past the ending $7FFF
; Uses:  D0-D3, A0, A1
; Apple: QuickDraw/Classic/RgnOp.m.a
;---------------------------------------------------------------------------------------------------
SectScan:
        CLR.W     D2                            ; A starts outside
        CLR.W     D3                            ; B starts outside
        BRA.S     SECTSCAN_SHARE

;---------------------------------------------------------------------------------------------------
; DiffScan                                                                                  $009762
;
; A minus B. A starts outside and B starts inside, which inverts B,
; and SectScan's walk then keeps the points that are in A only.
;
; In:    the same arguments as SectScan
; Out:   the same result as SectScan
; Apple: QuickDraw/Classic/RgnOp.m.a
;---------------------------------------------------------------------------------------------------
DiffScan:
        CLR.W     D2                            ; A starts outside. B is set inside below
        BRA.S     UNION2

;---------------------------------------------------------------------------------------------------
; UnionScan                                                                                 $009766
;
; Both flags start inside. The walk then intersects the inverted
; rows, and those edges are the edges of the union.
;
; In:    the same arguments as SectScan
; Out:   the same result as SectScan
; Apple: QuickDraw/Classic/RgnOp.m.a
;---------------------------------------------------------------------------------------------------
UnionScan:
        MOVEQ     #-1,D2                        ; A starts inside
UNION2:
        MOVEQ     #-1,D3                        ; B starts inside
SECTSCAN_SHARE:
        MOVE.W    (A0)+,D0
        MOVE.W    (A1)+,D1
NEXT:
        CMP.W     D1,D0
        BLT.S     ALESS                         ; A's next edge is first
        BGT.S     BLESS                         ; B's next edge is first
        CMPI.W    #$7FFF,D0
        BEQ.S     SKIP2_EXIT                    ; both lists are finished
        CMP.W     D3,D2
        BNE.S     SKIP0                         ; the flags disagree: the result does not change
        MOVE.W    D0,(A2)+                      ; the flags match, so the result changes
SKIP0:
        MOVE.W    (A0)+,D0
        NOT.W     D2                            ; A crosses an edge
        MOVE.W    (A1)+,D1
        NOT.W     D3                            ; B crosses an edge
        BRA.S     NEXT
ALESS:
        TST.W     D3
        BEQ.S     SKIP1                         ; B's flag is clear: A's edge is not written
        MOVE.W    D0,(A2)+                      ; A's edge changes the result
SKIP1:
        MOVE.W    (A0)+,D0
        NOT.W     D2                            ; A crosses an edge
        BRA.S     NEXT
BLESS:
        TST.W     D2
        BEQ.S     SKIP2                         ; A's flag is clear: B's edge is not written
        MOVE.W    D1,(A2)+                      ; B's edge changes the result
SKIP2:
        MOVE.W    (A1)+,D1
        NOT.W     D3                            ; B crosses an edge
        BRA.S     NEXT
SKIP2_EXIT:
        MOVE.W    #$7FFF,(A2)+                  ; end of the row
        RTS

;---------------------------------------------------------------------------------------------------
; InsetScan                                                                                 $0097A8
;
; Moves the vertical edges of A's row by D2. A positive distance
; moves each left edge to the right and each right edge to the left,
; and a run that closes up is dropped. A negative distance moves
; the edges apart, and a run that meets the previous run is joined
; to it. Zero copies the row.
;
; In:    A0     A's accumulated row, in pairs, ending with $7FFF
;        A2     where the new row is written
;        D2.W   the distance
; Out:   A2 is past the ending $7FFF
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Classic/RgnOp.m.a
;---------------------------------------------------------------------------------------------------
InsetScan:
        TST.W     D2
        BLT.S     OUTSET                        ; a negative distance grows the region
INSET:
        CMPI.W    #$7FFF,(A0)
        BEQ.S     OUTLOOP_CONT_2                ; no more runs
        MOVE.W    (A0)+,D0
        MOVE.W    (A0)+,D1
        ADD.W     D2,D0                         ; the left edge moves right
        SUB.W     D2,D1                         ; the right edge moves left
        CMP.W     D1,D0
        BGE.S     INSET                         ; the run has closed up
        MOVE.W    D0,(A2)+
        MOVE.W    D1,(A2)+
        BRA.S     INSET
OUTSET:
        MOVEA.W   #$8001,A1                     ; no previous run
        BRA.S     OUTLOOP_CHECK_END
OUTLOOP:
        MOVE.W    (A0)+,D0
        MOVE.W    (A0)+,D1
        ADD.W     D2,D0                         ; the left edge moves left
        SUB.W     D2,D1                         ; the right edge moves right
        CMP.W     A1,D0
        BGT.S     OUTLOOP_NO                    ; a gap remains before this run
        SUBQ.W    #2,A2                         ; drop the previous right edge. The runs join
        BRA.S     OUTLOOP_CONT
OUTLOOP_NO:
        MOVE.W    D0,(A2)+                      ; the left edge
OUTLOOP_CONT:
        MOVE.W    D1,(A2)+                      ; the right edge
        MOVEA.W   D1,A1                         ; this right edge, for the next run
OUTLOOP_CHECK_END:
        CMPI.W    #$7FFF,(A0)
        BNE.S     OUTLOOP
OUTLOOP_CONT_2:
        MOVE.W    #$7FFF,(A2)+                  ; end of the row
        RTS
