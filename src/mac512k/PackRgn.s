; PackRgn.s
; Makes a region from sorted inversion points
; $0098D6-$0099A8
;
; PackRgn writes a sorted list of points into a region. Fewer than four
; points become an empty region, ten bytes with a zero box. Four points
; become a rectangle: the first point is the top left and the fourth is
; the bottom right, and no point list is stored. More than four points
; keep the short form. Each v is written once, with its h values after
; it. $7FFF ends the row, and another $7FFF ends the region.
;
; Top is the v of the first point and bottom is the v of the last. Left
; and right are the least and greatest h. The block grows to the worst
; case before those points are written, then shrinks to the size used.
;
; Apple: QuickDraw/Classic/PackRgn.m.a

;---------------------------------------------------------------------------------------------------
; PackRgn                                                                                   $0098D6
;
; Builds the region described above. CloseRgn, MapRgn and InsetRgn sort
; the points, then call this. A rectangle stays ten bytes. Anything
; larger is the short form of the same points.
;
; In:    packPoints(A6)  handle of the points
;        packCount(A6)   how many
;        packDstRgn(A6)  the region that receives them
; Out:   the region is replaced. The arguments are removed.
;        A full heap stops with system error 25
; Uses:  A0. D0-D7 and A1-A4 are restored
; Apple: QuickDraw/Classic/PackRgn.m.a
;---------------------------------------------------------------------------------------------------
PackRgn:
        LINK.W    A6,#-packBounds
        MOVEM.L   D0-D7/A1-A4,-(SP)
        MOVEA.L   packPoints(A6),A4             ; handle of the points
        MOVEA.L   packDstRgn(A6),A3             ; the region
        MOVE.W    packCount(A6),D6              ; how many points
        MOVEA.L   (A3),A1
        MOVE.W    rgnSize(A1),D5                ; the size the block has now
        MOVEA.L   (A4),A0                       ; the points
        MOVE.W    #rgnData,D7                   ; ten bytes: an empty region or a rectangle
        CLR.L     -packBounds(A6)               ; top and left are zero
        CLR.L     botRight-packBounds(A6)       ; bottom and right are zero
        CMPI.W    #4,D6
        BGT.S     PACKRGN_NO                    ; more than four points
        BLT.W     PACKRGN_DONE                  ; fewer than four: the empty region stands
        MOVE.L    (A0),-packBounds(A6)          ; the first point, top left
        MOVE.L    $C(A0),botRight-packBounds(A6)  ; the fourth point, bottom right
        BRA.W     PACKRGN_DONE
PACKRGN_NO:
        MOVE.W    v(A0),-packBounds(A6)         ; top, the v of the first point
        MOVE.W    h(A0),D1                      ; the least h so far
        MOVE.W    D1,D2                         ; the greatest h so far
        MOVE.W    D6,D3
PACKRGN_LOOP:
        SUBQ.W    #1,D3
        BLT.S     ENDSCAN                       ; every point has been seen
        MOVE.L    (A0)+,D0                      ; one point. The low word is its h
        CMP.W     D1,D0
        BGE.S     PACKRGN_NO_2                  ; not a new left edge
        MOVE.W    D0,D1
        BRA.S     PACKRGN_LOOP
PACKRGN_NO_2:
        CMP.W     D2,D0
        BLE.S     PACKRGN_LOOP                  ; not a new right edge
        MOVE.W    D0,D2
        BRA.S     PACKRGN_LOOP
ENDSCAN:
        MOVE.W    D1,left-packBounds(A6)
        MOVE.W    D2,right-packBounds(A6)
        MOVE.W    v-4(A0),bottom-packBounds(A6) ; v of the last point
        MOVEQ     #3,D5
        ADD.W     D6,D5                         ; points plus three
        LSL.W     #2,D5                         ; worst case: twelve plus four bytes a point
        MOVE.L    A3,-(SP)
        MOVE.W    D5,-(SP)                      ; the block grows to that size
        JSR       SetHSize(PC)                  ; a full heap stops with system error 25
        MOVEA.L   (A4),A0                       ; the points again. The block may have moved
        MOVEA.L   (A3),A1
        ADDA.W    #rgnData,A1                   ; the first byte of the point list
        SUBQ.W    #1,D6                         ; DBF counts one fewer than the points
        MOVE.W    (A0)+,D0                      ; v of the first row
        BRA.S     PACKRGN_START
NEXTPT:
        CMP.W     (A0)+,D0                      ; v of the next point
        BEQ.S     VSAME                         ; it stays on this row
        MOVE.W    #$7FFF,(A1)+                  ; end of the row
        MOVE.W    -2(A0),D0                     ; the v just read
PACKRGN_START:
        MOVE.W    D0,(A1)+                      ; v, written once for the row
VSAME:
        MOVE.W    (A0)+,(A1)+                   ; h
        DBF       D6,NEXTPT
        MOVE.W    #$7FFF,(A1)+                  ; end of the last row
        MOVE.W    #$7FFF,(A1)+                  ; end of the region
        MOVEA.L   (A3),A0
        SUBA.L    A0,A1
        MOVE.W    A1,D7                         ; the size that was written
PACKRGN_DONE:
        MOVEA.L   (A3),A0
        MOVE.W    D7,(A0)+                      ; rgnSize
        MOVE.L    -packBounds(A6),(A0)+         ; top and left
        MOVE.L    botRight-packBounds(A6),(A0)+ ; bottom and right
        CMP.W     D7,D5
        BEQ.S     PACKRGN_SIZEOK                ; the block is already this size
        MOVE.L    A3,-(SP)
        MOVE.W    D7,-(SP)                      ; give the spare bytes back
        JSR       SetHSize(PC)
PACKRGN_SIZEOK:
        MOVEM.L   (SP)+,D0-D7/A1-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000A,SP                     ; the handle, the count and the region
        JMP       (A0)
