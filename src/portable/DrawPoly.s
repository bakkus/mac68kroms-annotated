; DrawPoly.s
; Fills a polygon
; $0232F2-$02344C
;
; The start of SORTVECTORS.s also tells about this file.
;
; FAULTS. DrawPoly has a fault.

;---------------------------------------------------------------------------------------------------
; DrawPoly                                                                                  $0232F2
;
; Fills a polygon. It makes a list of the lines of the polygon, with one more line back to the first
; point if the polygon is open. SORTVECTORS sorts the list and PAINTVECTOR draws the polygon. No
; region is necessary, and the pen does not move. If there is no memory for the list, the polygon
; does not show.
;
; If the polygon has 4 lines, and each of them is horizontal or vertical, the routine draws the
; rectangle around it with DrawRect.
;
; There is a fault in this test: it also accepts 4 lines that go back on themselves. For the points
; (0,0), (10,0), (10,5), (10,0), an L without an area, the routine fills the full rectangle of 10 by
; 5. The source of Color QuickDraw names a correction for L-shaped polygons of 1990-11-26
; (QuickPolys.a:12).
;
; PROCEDURE DrawPoly(poly: PolyHandle; mode: INTEGER; pat: Pattern)
;
; In:    10(SP).L  the polygon. It must have points: StdPoly calls this routine only if the bounds
;                  are not empty.
;        8(SP).W   mode
;        4(SP).L   address of the pattern
;        (A5).L    address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1
; Map:   DRAWPOLY
; Apple: QuickDraw/Classic/Polygons.m.a:1198-1351
;---------------------------------------------------------------------------------------------------
DrawPoly:
        LINK.W    A6,#-dpoBox
        MOVEA.L   dpoPoly(A6),A0
        MOVEA.L   (A0),A0
        MOVE.W    (A0)+,D0                      ; polySize. A0 = polyBBox from here
        CMPI.W    #polyPoints+5*4,D0            ; 5 points
        BNE.S     DrawPoly.chk4pt
        MOVE.L    polyPoints-2+4*4(A0),D1       ; the last point
        CMP.L     polyPoints-2(A0),D1           ; the first point
        BNE.S     DrawPoly.notRect              ; not closed: more than 4 lines
        BRA.S     DrawPoly.checkLines
DrawPoly.chk4pt:
        CMPI.W    #polyPoints+4*4,D0            ; 4 points: the line back to the first one closes the polygon
        BNE.S     DrawPoly.notRect
        ; Each line must have the same v or the same h at its 2 ends.
DrawPoly.checkLines:
        MOVEQ     #2,D0                         ; 3 lines, and then the line back
        ADDQ.W    #polyPoints-2,A0              ; A0 = a point, A1 = the next one
        LEA       4(A0),A1
DrawPoly.nxtPnt:
        CMPM.W    (A0)+,(A1)+                   ; v
        SEQ       D1
        CMPM.W    (A0)+,(A1)+                   ; h
        SEQ       D2
        OR.B      D1,D2
        BEQ.S     DrawPoly.notRect              ; an oblique line
        DBF       D0,DrawPoly.nxtPnt
        LEA       -3*4(A0),A1                   ; the first point again
        CMPM.W    (A0)+,(A1)+
        SEQ       D1
        CMPM.W    (A0)+,(A1)+
        SEQ       D2
        OR.B      D1,D2
        BEQ.S     DrawPoly.notRect
        LEA       -dpoBox(A6),A0
        MOVE.L    -4-8(A1),(A0)+                ; polyBBox: A1 is 4 after the first point
        MOVE.L    -4-4(A1),(A0)
        PEA       -dpoBox(A6)
        MOVE.W    dpoMode(A6),-(SP)
        MOVE.L    dpoPat(A6),-(SP)              ; pattern
        JSR       DrawRect(PC)
        BRA.W     DrawPoly.GoHome2
DrawPoly.notRect:
        MOVEM.L   D3-D5/A2,-(SP)
        MOVEA.L   (A5),A0                       ; QuickDraw globals
        MOVEA.L   (A0),A0                       ; thePort
        TST.W     pnVis(A0)
        BMI.W     DrawPoly.GoHome               ; the pen is hidden
        MOVEA.L   dpoPoly(A6),A0
        MOVE.L    A0,D0
        BEQ.W     DrawPoly.GoHome               ; no polygon
        _HLock
        MOVEA.L   (A0),A0
        MOVE.L    polyBBox(A0),-dpoBox(A6)
        MOVE.L    polyBBox+4(A0),-dpoBox+4(A6)
        MOVE.W    (A0),D4
        SUBI.W    #polyPoints,D4
        LSR.W     #2,D4                         ; D4 = number of points
        MOVEQ     #0,D0
        MOVE.W    D4,D0
        ADDQ.L    #1,D0                         ; and the line back to the first point
        ASL.L     #3,D0                         ; 8 bytes for each line
        _NewHandle
        TST.W     D0
        BNE.W     DrawPoly.TempError            ; no memory: draw nothing
        MOVEA.L   A0,A2                         ; A2 = the list of lines
        _HLock
        MOVEQ     #0,D3                         ; D3 = number of lines in the list
        MOVEA.L   dpoPoly(A6),A1
        MOVEA.L   (A1),A1
        ADDA.W    #polyPoints,A1
        MOVE.L    (A1)+,D5                      ; D5 = the first point
        MOVE.W    D4,D2
        SUBQ.L    #1,D2                         ; n points have n - 1 lines between them
        MOVEA.L   (A2),A0
        BRA.S     DrawPoly.PolyEnd
        ; Write a line for each pair of points: the upper point, the height and the width. If the
        ; line goes up, the height is negative, and the width is from the lower to the upper point.
DrawPoly.PolyLoop:
        MOVE.L    D5,D4                         ; D4 = the point before
        MOVE.L    (A1)+,D5
        MOVE.L    D4,D0
        MOVE.L    D5,D1
        SUB.W     D0,D1                         ; difference of h
        SWAP      D0
        SWAP      D1
        SUB.W     D0,D1                         ; difference of v
        BEQ.S     DrawPoly.PolyEnd              ; PAINTVECTOR does not need horizontal lines
        BMI.S     DrawPoly.Upwards              ; the line goes up: start with its other point
        MOVE.L    D4,(A0)+
        BRA.S     DrawPoly.IncVCount
DrawPoly.Upwards:
        MOVE.L    D5,(A0)+
DrawPoly.IncVCount:
        ADDQ.W    #1,D3
        SWAP      D1                            ; the height into the high word
        MOVE.L    D1,(A0)+
DrawPoly.PolyEnd:
        DBF       D2,DrawPoly.PolyLoop
        ; Close the polygon: the same for the line from the last point to the first one.
        MOVE.L    D5,D4
        MOVEA.L   dpoPoly(A6),A1
        MOVEA.L   (A1),A1
        MOVE.L    polyPoints(A1),D5
        CMP.L     D4,D5
        BEQ.S     DrawPoly.PolyDone             ; it is closed
        MOVE.L    D4,D0
        MOVE.L    D5,D1
        SUB.W     D0,D1
        SWAP      D0
        SWAP      D1
        SUB.W     D0,D1
        BEQ.S     DrawPoly.PolyDone             ; a horizontal line
        BMI.S     DrawPoly.Upwards2
        MOVE.L    D4,(A0)+
        BRA.S     DrawPoly.IncVCount2
DrawPoly.Upwards2:
        MOVE.L    D5,(A0)+
DrawPoly.IncVCount2:
        ADDQ.W    #1,D3
        SWAP      D1
        MOVE.L    D1,(A0)+
DrawPoly.PolyDone:
        MOVEA.L   dpoPoly(A6),A0
        _HUnlock
        MOVE.L    (A2),-(SP)                    ; the list
        MOVE.W    D3,-(SP)
        JSR       SORTVECTORS(PC)
        MOVE.L    (A2),-(SP)
        MOVE.W    D3,-(SP)
        ST        -(SP)                         ; the even-odd rule
        PEA       -dpoBox(A6)
        MOVE.W    dpoMode(A6),-(SP)
        MOVE.L    dpoPat(A6),-(SP)              ; pattern
        JSR       PAINTVECTOR(PC)
        MOVEA.L   A2,A0
        _HUnlock
        MOVEA.L   A2,A0
        _DisposHandle
        BRA.S     DrawPoly.GoHome
DrawPoly.TempError:
        MOVEA.L   dpoPoly(A6),A0
        _HUnlock
DrawPoly.GoHome:
        MOVEM.L   (SP)+,D3-D5/A2
DrawPoly.GoHome2:
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$A,SP                        ; remove the arguments
        JMP       (A0)
