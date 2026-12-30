; PutLine.s
; Changes a line into inversion points and adds them to the points of an open region
; $019E3A-$019F28
;
; The start of StdLine.s also tells about this file.
;
; FAULTS. PutLine has a fault.

;---------------------------------------------------------------------------------------------------
; PutLine                                                                                   $019E3A
;
; Changes a line into inversion points and adds them to the points of an open region. An inversion
; point is a location where the difference between a row and the row above it starts or stops.
; Only horizontal parts have such points. Thus a slanted line becomes a staircase, and a vertical
; line gives no points.
;
; There is a fault in the calculation of the space. It uses signed words, and no code here examines
; the limit. If the new size is more than 32767 and the old size is not, the block does not become
; larger. The routine then writes the points after its end. If the number of bytes in use is more
; than 32767, it writes them before the block. One line with 4095 pixels or more in the 2 directions
; is sufficient. For a polygon, the sum of all its lines counts: 14 edges of 490 by 340 pixels are
; sufficient.
;
; PROCEDURE PutLine(pt1, pt2: Point; buf: Handle; VAR index, bufMax: INTEGER)
;
; In:    20(SP).L  one end of the line
;        16(SP).L  the other end
;        12(SP).L  the handle of the points
;        8(SP).L  address of a word: the number of bytes in use
;        4(SP).L  address of a word: the size of the block
; Out:   the points in the block, and the 2 words. If the block cannot grow, the system stops with
;        error 25
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/PutLine.m.a:45-236
;---------------------------------------------------------------------------------------------------
PutLine:
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVE.W    plPt1+h(SP),D2
        MOVE.W    plPt2+h(SP),D4
        CMP.W     D2,D4
        BEQ.W     PutLine.GOHOME                ; vertical: no points
        ; Each step of the staircase has 2 points, 8 bytes. The number of steps is not more than the
        ; smaller distance + 1.
        MOVE.W    D2,D0
        SUB.W     D4,D0
        BPL.S     PutLine.DHPOS
        NEG.W     D0
PutLine.DHPOS:
        MOVE.W    plPt1+v(SP),D1                ; D0 = the width
        SUB.W     plPt2+v(SP),D1
        BPL.S     PutLine.DVPOS
        NEG.W     D1
PutLine.DVPOS:
        CMP.W     D1,D0                         ; D1 = the height
        BLE.S     PutLine.DHLESS
        MOVE.W    D1,D0
PutLine.DHLESS:
        ADDQ.W    #1,D0
        LSL.W     #3,D0                         ; D0 = number of bytes for the line
        MOVEA.L   plBuf(SP),A3
        MOVEA.L   plIndex(SP),A4
        ADD.W     (A4),D0                       ; D0 = the new number of bytes in use
        MOVEA.L   plBufMax(SP),A0
        CMP.W     (A0),D0                       ; is the block large enough?
        BLE.S     PutLine.NOGROW
        ADDI.W    #$200,D0                      ; no: add 512 bytes more than necessary
        MOVE.W    D0,(A0)
        MOVE.L    A3,-(SP)
        MOVE.W    D0,-(SP)
        JSR       SetHSize(PC)
        MOVE.W    plPt1+h(SP),D2                ; load D2 again after the call
PutLine.NOGROW:
        MOVEA.L   (A3),A3
        ADDA.W    (A4),A3                       ; A3 = the first free byte
        MOVE.W    plPt1+v(SP),D1
        MOVE.W    plPt2+v(SP),D3
        CMP.W     D1,D3
        BNE.S     PutLine.slanted               ; slanted
        ; Horizontal: the 2 ends are the points.
        MOVE.W    D1,(A3)+
        MOVE.W    D2,(A3)+
        MOVE.W    D3,(A3)+
        MOVE.W    D4,(A3)+
        BRA.S     PutLine.DONE
PutLine.slanted:
        BGT.S     PutLine.NOSWAP                ; pt1 is at the top
        EXG       D1,D3
        EXG       D2,D4
PutLine.NOSWAP:
        MOVE.W    D1,D6                         ; D6 = the row
        ; D7 = slope, the horizontal change for each row, a Fixed number.
        CLR.L     -(SP)                         ; space for the result
        MOVE.W    D4,-(SP)
        SUB.W     D2,(SP)
        MOVE.W    D3,-(SP)
        SUB.W     D1,(SP)
        JSR       ([$FA4.W,ZA0,ZA0.W])          ; _FixRatio
        MOVE.L    (SP)+,D7
        ; D1 = the horizontal coordinate, a Fixed number. It starts at the top end + 1/2 + slope/2,
        ; the center of the row.
        MOVE.W    D2,D1
        SWAP      D1
        MOVE.W    #-$8000,D1
        MOVE.L    D7,D0
        ASR.L     #1,D0
        ADD.L     D0,D1
        ; Adjust the start for the slope: + slope if it is from 0 to less than 1, + 1 if it is less
        ; than -1. DrawLine adjusts its left edge with the same values. If the slope is positive, it
        ; also subtracts pen height * slope. Thus the outline has the left edge of a line that has a
        ; pen of height 0. No source tells why an outline has this edge.
        MOVE.L    #$10000,D0                    ; 1.0
        TST.L     D7
        BMI.S     PutLine.NEGSLOPE              ; the line goes to the left
        CMP.L     D0,D7
        BGE.S     PutLine.SLOPEOK
        ADD.L     D7,D1
        BRA.S     PutLine.SLOPEOK
PutLine.NEGSLOPE:
        CMPI.L    #-$10000,D7                   ; -1.0
        BGE.S     PutLine.SLOPEOK
        ADD.L     D0,D1
PutLine.SLOPEOK:
        MOVE.W    D2,D5                         ; D5 = the coordinate at the last point
        ; For each row: if the integer part changed, add the 2 ends of a horizontal step.
PutLine.LOOP:
        SWAP      D1
        CMP.W     D1,D5
        BEQ.S     PutLine.NOCHNG                ; no step in this row
        MOVE.W    D6,(A3)+                      ; from the last coordinate
        MOVE.W    D5,(A3)+
        MOVE.W    D1,D5
        MOVE.W    D6,(A3)+                      ; to the new one
        MOVE.W    D5,(A3)+
PutLine.NOCHNG:
        SWAP      D1                            ; the next row
        ADDQ.W    #1,D6
        ADD.L     D7,D1
        CMP.W     D6,D3                         ; at the bottom?
        BNE.S     PutLine.LOOP
        ; The last step goes to the accurate end of the line. Thus lines that touch at an end make a
        ; closed outline.
        CMP.W     D4,D5
        BEQ.S     PutLine.DONE
        MOVE.W    D6,(A3)+
        MOVE.W    D5,(A3)+
        MOVE.W    D6,(A3)+
        MOVE.W    D4,(A3)+
PutLine.DONE:
        MOVEA.L   plBuf(SP),A0                  ; calculate the new size
        SUBA.L    (A0),A3
        MOVE.W    A3,(A4)                       ; the new number of bytes in use
PutLine.GOHOME:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        MOVEA.L   (SP)+,A0
        ADDA.W    #20,SP                        ; remove the arguments
        JMP       (A0)
