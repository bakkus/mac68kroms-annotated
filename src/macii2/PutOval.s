; PutOval.s
; Adds the outline of a round rectangle to the open region, as inversion points
; $025F8A-$0260B4
;
; The start of StdPoly.s also tells about this file.
;
; FAULTS. PutOval has a fault.

;---------------------------------------------------------------------------------------------------
; PutOval                                                                                   $025F8A
;
; Adds the outline of a round rectangle to the open region, as inversion points. An inversion point
; is a corner of the outline on the grid of pixels. The routine goes down the oval row by row, as
; DrawArc does. Where the left or the right edge moves, it adds 2 points: the new position and the
; last one. CloseRgn makes a region from all points in the buffer.
;
; ADDA.W extends the sign of rgnIndex and rgnMax. If only rgnMax is 32768 or more, A1 is before the
; start of the block. Then each call of PUTPT adds 1024 to the size. After at most 32 calls, the
; size word becomes small again, and SetHSize makes the block small. If rgnIndex is 32768 or more,
; the points go before the block. Thus the points can go out of the block, as in PutRect.
;
; In:    4(SP).L   address of the size of the buffer (rgnMax), a word
;        8(SP).L   address of the offset of the next point (rgnIndex), a word
;        $C(SP).L  handle of the buffer
;        $10(SP).W height of the corner ovals
;        $12(SP).W width of the corner ovals
;        $14(SP).L address of the rectangle
; Out:   points in the buffer, the index and the size. If memory is full, SetHSize stops with system
;        error 25.
; Uses:  A0
; Name:  Apple, PutOval.m.a:44
; Apple: QuickDraw/Classic/PutOval.m.a:44-215
;---------------------------------------------------------------------------------------------------
PutOval:
        LINK.W    A6,#-poOldRight               ; poOldRight is the last field, thus this is the size of the frame
        MOVEM.L   D0-D7/A1-A5,-(SP)
        MOVEA.L   poRect(A6),A0
        LEA       -poOval(A6),A1
        MOVE.W    poOvWd(A6),D2
        MOVE.W    poOvHt(A6),D1
        JSR       InitOval(PC)
        MOVE.W    -poOval+LEFTMOSTEDGE(A6),-poOldLeft(A6) ; only the integer part of the edge
        MOVE.W    -poOval+RIGHTMOSTEDGE(A6),-poOldRight(A6)
        ; Between the top and the bottom corners the sides are straight, and the oval must not move.
        ; For an oval, this part is empty.
        MOVE.W    poOvHt(A6),D0
        ASR.W     #1,D0
        ADD.W     -poOval+OVALTOP(A6),D0
        MOVE.W    D0,-poSkipTop(A6)             ; top + half the height of the corners
        MOVEA.L   poRect(A6),A0
        ADD.W     bottom(A0),D0
        SUB.W     (A0),D0
        SUB.W     poOvHt(A6),D0
        MOVE.W    D0,-poSkipBot(A6)             ; plus the height of the straight sides
        ; PUTPT keeps 3 addresses in registers: A1 = end of the buffer, A2 = start, A3 = the next
        ; free point.
        MOVEA.L   poBuf(A6),A3
        MOVEA.L   (A3),A3
        MOVEA.L   A3,A2
        MOVEA.L   poIndex(A6),A0
        ADDA.W    (A0),A3
        MOVEA.L   A2,A1
        MOVEA.L   poMax(A6),A0
        ADDA.W    (A0),A1
        ; The top edge: a point at each end.
        MOVE.W    -poOval+OVALTOP(A6),D6
        MOVE.W    -poOldLeft(A6),D5
        BSR.S     PUTPT
        MOVE.W    -poOldRight(A6),D5
        BSR.S     PUTPT
PutOval.NXTVERT:
        CMP.W     -poSkipTop(A6),D6             ; the next row
        BLT.S     PutOval.YESBUMP               ; in the top corners
        CMP.W     -poSkipBot(A6),D6
        BLT.S     PutOval.RIGHTOK               ; straight sides: no change
PutOval.YESBUMP:
        MOVEM.L   D6/A1-A3,-(SP)
        LEA       -poOval(A6),A3
        MOVE.W    D6,D0
        JSR       BumpOval(PC)                  ; calculate the edges of this row
        MOVEM.L   (SP)+,D6/A1-A3
        MOVE.W    -poOval+LEFTMOSTEDGE(A6),D5
        CMP.W     -poOldLeft(A6),D5
        BEQ.S     PutOval.LEFTOK                ; the left edge did not move
        BSR.S     PUTPT
        MOVE.W    -poOldLeft(A6),D5             ; and the last one, on the same row
        BSR.S     PUTPT
        MOVE.W    -poOval+LEFTMOSTEDGE(A6),-poOldLeft(A6)
PutOval.LEFTOK:
        MOVE.W    -poOval+RIGHTMOSTEDGE(A6),D5
        CMP.W     -poOldRight(A6),D5
        BEQ.S     PutOval.RIGHTOK               ; the right edge did not move
        BSR.S     PUTPT
        MOVE.W    -poOldRight(A6),D5
        BSR.S     PUTPT
        MOVE.W    -poOval+RIGHTMOSTEDGE(A6),-poOldRight(A6)
PutOval.RIGHTOK:
        ADDQ.W    #1,D6                         ; the next row
        CMP.W     -poOval+OVALBOT(A6),D6
        BLT.S     PutOval.NXTVERT
        ; The bottom edge: a point at each end.
        MOVE.W    -poOldLeft(A6),D5
        BSR.S     PUTPT
        MOVE.W    -poOldRight(A6),D5
        BSR.S     PUTPT
        SUBA.L    A2,A3
        MOVEA.L   poIndex(A6),A0
        MOVE.W    A3,(A0)                       ; the new index
        MOVEM.L   (SP)+,D0-D7/A1-A5
        UNLK      A6
        RTD       #$14

;---------------------------------------------------------------------------------------------------
; PUTPT                                                                                     $02606C
;
; Adds one point to the buffer of PutOval. If the point is the same as the last one, the routine
; removes that one and adds no point: 2 inversions at the same position cancel. If the buffer is
; full, it makes the buffer 256 points larger. Then the block can move, thus A1-A3 change.
;
; In:    D5.W  horizontal coordinate
;        D6.W  vertical coordinate
;        A1.L  end of the buffer
;        A2.L  start of the buffer
;        A3.L  the next free point
;        A6.L  frame of PutOval
; Out:   A1-A3 the new values. If memory is full, SetHSize stops with system error 25.
; Uses:  A1-A3
; Name:  Apple, PutOval.m.a:233
; Apple: QuickDraw/Classic/PutOval.m.a:233-276
;---------------------------------------------------------------------------------------------------
PUTPT:
        CMPA.L    A1,A3
        BLT.S     PUTPT.SIZEOK                  ; there is space
        ; Make the buffer larger. Change the addresses to offsets before the block moves, and back
        ; after that.
        SUBA.L    A2,A3
        SUBA.L    A2,A1
        ADDA.W    #256*4,A1                     ; 4 bytes for each point
        MOVEM.L   D0-A3,-(SP)
        MOVEA.L   poMax(A6),A0
        MOVE.W    A1,(A0)
        MOVE.L    poBuf(A6),-(SP)
        MOVE.W    A1,-(SP)
        JSR       SetHSize(PC)
        MOVEM.L   (SP)+,D0-A3
        MOVEA.L   poBuf(A6),A2                  ; the handle gives the new start
        MOVEA.L   (A2),A2
        ADDA.L    A2,A3
        ADDA.L    A2,A1
PUTPT.SIZEOK:
        CMPA.L    A2,A3
        BEQ.S     PUTPT.APPEND                  ; the buffer is empty: there is no last point
        CMP.W     h-4(A3),D5                    ; the same horizontal coordinate?
        BNE.S     PUTPT.APPEND
        CMP.W     v-4(A3),D6                    ; the same vertical coordinate?
        BNE.S     PUTPT.APPEND
        SUBQ.W    #4,A3                         ; the points are the same: remove the last point
        RTS
PUTPT.APPEND:
        MOVE.W    D6,(A3)+                      ; a point is v, then h
        MOVE.W    D5,(A3)+
        RTS
