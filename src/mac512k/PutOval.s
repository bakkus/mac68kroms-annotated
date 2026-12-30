; PutOval.s
; PutOval
; $007E50-$007F86
;
; PutOval adds the outline of a round rectangle to the open region, as
; inversion points. Each point is a corner of that outline. The routine
; walks the rows the way DrawArc does. Where the left or the right edge
; moves, it records the new position and the previous one. CloseRgn sorts
; the points and packs the region.
;
; The frame keeps the last left and right edges, the rows where the straight
; sides begin and end, and the oval state that InitOval and BumpOval use.
; On a plain oval the straight span is empty, because the corner height is
; the height of the rectangle.
;
; Apple: QuickDraw/Classic/PutOval.m.a

;---------------------------------------------------------------------------------------------------
; PutOval                                                                                   $007E50
;
; ADDA.W sign-extends the index and the size. At 32768 or more, the pointer
; lies before the block. Each growth adds 1024 to that size. Thirty-two
; growths from 32768 leave a size of 0, and SetHSize shrinks the block. An
; index that large writes the points before the block.
;
; In:    poMax(A6)    address of the buffer size, a word
;        poIndex(A6)  address of the next point's offset, a word
;        poBuf(A6)    handle of the buffer
;        poOvHt(A6)   height of the corner ovals
;        poOvWd(A6)   width of the corner ovals
;        poRect(A6)   address of the rectangle
; Out:   the points, the index, and the size if the buffer grew. The
;        arguments are removed. A full heap makes SetHSize stop with
;        system error 25
; Uses:  A0. D0-D7 and A1-A5 are restored
; Apple: QuickDraw/Classic/PutOval.m.a
;---------------------------------------------------------------------------------------------------
PutOval:
        LINK.W    A6,#-$32                      ; last edges, skip rows, and the oval state
        MOVEM.L   D0-D7/A1-A5,-(SP)
        MOVEA.L   poBuf(A6),A3
        MOVEA.L   (A3),A3
        MOVEA.L   A3,A2                         ; A2 = start of the buffer
        MOVEA.L   poIndex(A6),A0
        ADDA.W    (A0),A3                       ; A3 = the next point. The index is sign-extended
        MOVEA.L   A2,A1
        MOVEA.L   poMax(A6),A0
        ADDA.W    (A0),A1                       ; A1 = the end. The size is sign-extended
        MOVE.L    poRect(A6),-(SP)
        PEA       -$2A(A6)                      ; the oval state
        MOVE.W    poOvWd(A6),-(SP)
        MOVE.W    poOvHt(A6),-(SP)
        JSR       InitOval(PC)
        MOVE.W    -$24(A6),-$30(A6)             ; integer part of the left edge
        MOVE.W    -$20(A6),-$32(A6)             ; integer part of the right edge
        MOVE.W    poOvHt(A6),D0
        ASR.W     #1,D0
        ADD.W     -$2A(A6),D0                   ; the top of the oval
        MOVE.W    D0,-$2C(A6)                   ; first row of the straight sides
        MOVEA.L   poRect(A6),A0
        ADD.W     bottom(A0),D0
        SUB.W     (A0),D0                       ; the top of the rectangle
        SUB.W     poOvHt(A6),D0
        MOVE.W    D0,-$2E(A6)                   ; first row of the bottom corners
        MOVE.W    -$2A(A6),D6                   ; the top row
        MOVE.W    -$30(A6),D5
        JSR       PUTPT(PC)                     ; top edge, at the left
        MOVE.W    -$32(A6),D5
        JSR       PUTPT(PC)                     ; top edge, at the right
NXTVERT:
        CMP.W     -$2C(A6),D6
        BLT.S     PUTOVAL_YESBUMP               ; still in the top corners
        CMP.W     -$2E(A6),D6
        BLT.S     PUTOVAL_YESBUMP_SKIP          ; straight sides: the edges stay put
PUTOVAL_YESBUMP:
        PEA       -$2A(A6)                      ; a corner row
        MOVE.W    D6,-(SP)
        JSR       BumpOval(PC)                  ; the edges of this row
        MOVE.W    -$24(A6),D5
        CMP.W     -$30(A6),D5
        BEQ.S     PUTOVAL_YESBUMP_OK            ; the left edge stayed
        JSR       PUTPT(PC)                     ; the new left edge
        MOVE.W    -$30(A6),D5                   ; and the last one, on this row
        JSR       PUTPT(PC)
        MOVE.W    -$24(A6),-$30(A6)
PUTOVAL_YESBUMP_OK:
        MOVE.W    -$20(A6),D5
        CMP.W     -$32(A6),D5
        BEQ.S     PUTOVAL_YESBUMP_SKIP          ; the right edge stayed
        JSR       PUTPT(PC)
        MOVE.W    -$32(A6),D5
        JSR       PUTPT(PC)
        MOVE.W    -$20(A6),-$32(A6)
PUTOVAL_YESBUMP_SKIP:
        ADDQ.W    #1,D6
        CMP.W     -$28(A6),D6                   ; the bottom of the oval
        BLT.S     NXTVERT
        MOVE.W    -$30(A6),D5
        JSR       PUTPT(PC)                     ; bottom edge, at the left
        MOVE.W    -$32(A6),D5
        JSR       PUTPT(PC)                     ; bottom edge, at the right
        SUBA.L    A2,A3
        MOVEA.L   poIndex(A6),A0
        MOVE.W    A3,(A0)                       ; the new index
        MOVEM.L   (SP)+,D0-D7/A1-A5
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$0014,SP                     ; the rectangle, the oval and the three addresses
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; PUTPT                                                                                     $007F3E
;
; Adds one point to the buffer. The same place as the last point cancels
; that point: two inversions there remove each other. A full buffer grows
; by 256 points. The block can move, so A1, A2 and A3 are rebuilt from the
; handle.
;
; In:    D5.W  horizontal coordinate
;        D6.W  vertical coordinate
;        A1.L  end of the buffer
;        A2.L  start of the buffer
;        A3.L  the next free point
;        A6.L  frame of PutOval
; Out:   A1-A3 the new values. A full heap makes SetHSize stop with
;        system error 25
; Uses:  A1-A3
; Apple: QuickDraw/Classic/PutOval.m.a
;---------------------------------------------------------------------------------------------------
PUTPT:
        CMPA.L    A1,A3
        BLT.S     PUTOVAL_SIZEOK                ; there is room
        SUBA.L    A2,A3                         ; offsets, before the block moves
        SUBA.L    A2,A1
        ADDA.W    #$0400,A1                     ; 256 points, four bytes each
        MOVEM.L   D0-D7/A0-A3,-(SP)
        MOVEA.L   poMax(A6),A0
        MOVE.W    A1,(A0)                       ; the new size
        MOVE.L    poBuf(A6),-(SP)
        MOVE.W    A1,-(SP)
        JSR       SetHSize(PC)
        MOVEM.L   (SP)+,D0-D7/A0-A3
        MOVEA.L   poBuf(A6),A2                  ; the handle has the new start
        MOVEA.L   (A2),A2
        ADDA.L    A2,A3
        ADDA.L    A2,A1
PUTOVAL_SIZEOK:
        CMPA.L    A2,A3
        BEQ.S     APPEND                        ; the buffer has no last point
        CMP.W     h-4(A3),D5                    ; the same horizontal coordinate
        BNE.S     APPEND
        CMP.W     v-4(A3),D6                    ; the same vertical coordinate
        BNE.S     APPEND
        SUBQ.W    #4,A3                         ; the same place cancels the last point
        RTS
APPEND:
        MOVE.W    D6,(A3)+                      ; vertical, then horizontal
        MOVE.W    D5,(A3)+
        RTS
