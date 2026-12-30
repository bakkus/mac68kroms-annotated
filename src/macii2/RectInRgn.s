; RectInRgn.s
; Tells if a rectangle touches a region
; $023C44-$023CCE
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; RectInRgn                                                                                 $023C44
;
; Tells if a rectangle touches a region. If the region is not a rectangle, the routine makes each
; row of the region as bits in a buffer, but only for the area of the rectangle. Then it looks for a
; bit that is 1.
;
; FUNCTION RectInRgn(r: Rect; rgn: RgnHandle): BOOLEAN
;
; In:    8(SP).L   address of the Rect
;        4(SP).L   the region
; Out:   12(SP).B  TRUE if one or more pixels of the rectangle are in the region
; Uses:  A0
; Apple: QuickDraw/Regions.a:1010-1103
;---------------------------------------------------------------------------------------------------
RectInRgn:
        LINK.W    A6,#-rirState
        MOVEM.L   D0-D7/A1-A5,-(SP)
        MOVE.L    SP,-rirSaveSP(A6)
        CLR.B     rirResult(A6)                 ; result = FALSE
        MOVEA.L   rirRgn(A6),A1
        MOVEA.L   (A1),A1                       ; data of the region
        ; First make sure that the rectangle touches the bounds of the region.
        MOVE.L    rirRect(A6),-(SP)
        PEA       rgnBBox(A1)
        MOVE.W    #2,-(SP)                      ; 2 rectangles
        PEA       -rirMinRect(A6)
        JSR       ([$1A84.W,ZA0,ZA0.W])         ; trap $AB21: RSect
        BEQ.S     RectInRgn.GOHOME              ; it does not touch them: FALSE
        CMPI.W    #rgnData,(A1)                 ; rgnSize
        BEQ.S     RectInRgn.RETTRUE             ; a rectangle: TRUE
        ; InitRgn puts the buffer for one row on the stack.
        MOVEA.L   A1,A0
        LEA       -rirState(A6),A1
        MOVE.W    left-rirMinRect(A6),D0        ; minH
        MOVE.W    right-rirMinRect(A6),D1       ; maxH
        MOVE.W    D0,D2                         ; leftH: the first bit of the buffer is minH
        JSR       InitRgn(PC)
        MOVE.W    scanSize(A1),D5               ; number of longs - 1
        MOVE.W    top-rirMinRect(A6),D0
        JSR       ([$1A88.W,ZA0,ZA0.W])         ; trap $AB22: SeekRgn
        MOVE.W    bottom-rirMinRect(A6),D6
        ; Look at the row. If it has no bit, go to the next v where the region changes. The rows
        ; between them are all the same.
RectInRgn.TESTBUF:
        MOVEA.L   scanBuf(A1),A0
        MOVE.W    D5,D0
RectInRgn.NXTLONG:
        TST.L     (A0)+
        DBNE      D0,RectInRgn.NXTLONG
        BNE.S     RectInRgn.RETTRUE             ; a bit is 1
        MOVE.W    nextV(A1),D0
        CMP.W     D0,D6
        BLE.S     RectInRgn.GOHOME              ; the region does not change again in the rectangle: FALSE
        JSR       ([$1A88.W,ZA0,ZA0.W])         ; trap $AB22: SeekRgn
        BRA.S     RectInRgn.TESTBUF
RectInRgn.RETTRUE:
        ADDQ.B    #1,rirResult(A6)              ; result = TRUE
RectInRgn.GOHOME:
        MOVEA.L   -rirSaveSP(A6),SP             ; remove the buffer
        MOVEM.L   (SP)+,D0-D7/A1-A5
        UNLK      A6
        RTD       #8
