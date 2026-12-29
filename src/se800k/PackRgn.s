; PackRgn.s
; Makes a region from a sorted list of inversion points
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PackRgn
;
; Makes a region from a sorted list of inversion points. It calculates the bounds and writes the
; points in the short form of a region: each v only one time, with all its h values after it.
;
; PROCEDURE PackRgn(srcHandle: Handle; nPoints: INTEGER; dstRgn: RgnHandle)
;
; In:    10(SP).L  handle of the points
;        8(SP).W   number of points
;        4(SP).L   the region that gets the result
; Out:   none. If memory is full, SetHSize stops with system error 25.
; Uses:  A0
; Apple: QuickDraw/Classic/PackRgn.m.a:17-167
;---------------------------------------------------------------------------------------------------
PackRgn:
        LINK.W    A6,#-packBounds
        MOVEM.L   D0-D7/A1-A4,-(SP)
        MOVEA.L   packPoints(A6),A4             ; A4 = points
        MOVEA.L   packDstRgn(A6),A3             ; A3 = region
        MOVE.W    packCount(A6),D6              ; number of points
        MOVEA.L   (A3),A1
        MOVE.W    (A1),D5                       ; D5 = rgnSize, the size of the block
        MOVEA.L   (A4),A0
        MOVEQ     #rgnData,D7                   ; D7 = size of a rectangular region
        CLR.L     -packBounds(A6)               ; the bounds are empty
        CLR.L     botRight-packBounds(A6)
        CMPI.W    #4,D6
        BGT.S     PackRgn.notRect               ; more than 4 points: not a rectangle
        BLT.S     PackRgn.store                 ; less than 4 points: an empty region
        ; 4 points are a rectangle. The first point is top left, the last point is bottom right.
        MOVE.L    (A0),-packBounds(A6)
        MOVE.L    $C(A0),botRight-packBounds(A6) ; fourth point
        BRA.S     PackRgn.store
        ; Find the bounds. Top is the v of the first point, bottom is the v of the last point. For
        ; left and right, look at all points.
PackRgn.notRect:
        MOVE.W    (A0),-packBounds(A6)
        MOVE.W    h(A0),D1                      ; D1 = smallest h
        MOVE.W    D1,D2                         ; D2 = largest h
        MOVE.W    D6,D3
PackRgn.nextBound:
        SUBQ.W    #1,D3
        BLT.S     PackRgn.boundsDone            ; all points are done
        MOVE.L    (A0)+,D0
        CMP.W     D1,D0
        BGE.S     PackRgn.notLeft
        MOVE.W    D0,D1                         ; new smallest h
        BRA.S     PackRgn.nextBound
PackRgn.notLeft:
        CMP.W     D2,D0
        BLE.S     PackRgn.nextBound
        MOVE.W    D0,D2                         ; new largest h
        BRA.S     PackRgn.nextBound
PackRgn.boundsDone:
        MOVE.W    D1,left-packBounds(A6)
        MOVE.W    D2,right-packBounds(A6)
        MOVE.W    v-4(A0),bottom-packBounds(A6) ; the last point
        ; Make the block large enough for the worst case, where each v has only 2 points: 12 + 4 *
        ; points.
        MOVEQ     #3,D5
        ADD.W     D6,D5                         ; number of points + 3
        LSL.W     #2,D5
        MOVE.L    A3,-(SP)
        MOVE.W    D5,-(SP)
        JSR       SetHSize(PC)
        MOVEA.L   (A4),A0                       ; points
        MOVEA.L   (A3),A1                       ; region
        ADDA.W    D7,A1                         ; first byte of the data
        SUBQ.W    #1,D6
        MOVE.W    (A0)+,D0                      ; first v
        MOVE.W    #$7FFF,D1                     ; end mark
        BRA.S     PackRgn.newRow
        ; Write the v only if it is different from the v of the last point.
PackRgn.nextPoint:
        CMP.W     (A0)+,D0
        BEQ.S     PackRgn.sameRow               ; the same v
        MOVE.W    D1,(A1)+                      ; end mark of the row
        MOVE.W    -2(A0),D0                     ; new v
PackRgn.newRow:
        MOVE.W    D0,(A1)+
PackRgn.sameRow:
        MOVE.W    (A0)+,(A1)+                   ; h
        DBF       D6,PackRgn.nextPoint
        MOVE.W    D1,(A1)+                      ; end mark of the row
        MOVE.W    D1,(A1)+                      ; end mark of the region
        MOVEA.L   (A3),A0
        SUBA.L    A0,A1
        MOVE.W    A1,D7                         ; D7 = rgnSize
        ; Write the size and the bounds, and give the memory that is not necessary back.
PackRgn.store:
        MOVEA.L   (A3),A0
        MOVE.W    D7,(A0)+                      ; rgnSize
        MOVE.L    -packBounds(A6),(A0)+         ; rgnBBox
        MOVE.L    botRight-packBounds(A6),(A0)+
        CMP.W     D7,D5                         ; the block has this size
        BEQ.S     PackRgn.exit
        MOVE.L    A3,-(SP)
        MOVE.W    D7,-(SP)
        JSR       SetHSize(PC)
PackRgn.exit:
        MOVEM.L   (SP)+,D0-D7/A1-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$A,SP                        ; remove the arguments
        JMP       (A0)
