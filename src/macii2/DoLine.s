; DoLine.s
; Draws one line for StdLine and for the lines of a polygon, and moves the pen to its end
; $019CC8-$019D50
;
; The start of StdLine.s also tells about this file.
;
; FAULTS. DoLine has a fault.

;---------------------------------------------------------------------------------------------------
; DoLine                                                                                    $019CC8
;
; Draws one line for StdLine and for the lines of a polygon, and moves the pen to its end. If a
; polygon or region is open, the routine also saves the line there.
;
; If a polygon is open, the line goes into the polygon and not into an open region.
;
; There is a fault. The size of a polygon is a signed word, and no code here examines its limit.
; When the size is more than 32767, the index is negative, and the next point goes to memory before
; the block.
;
; In:    4(SP).L  the new point
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Lines.a:250-313 (a later form)
;---------------------------------------------------------------------------------------------------
DoLine:
        MOVEM.L   D6-D7/A3-A4,-(SP)
        MOVEA.L   (A5),A4                       ; A4 = the QuickDraw globals
        MOVEA.L   (A4),A3                       ; A3 = the port
        MOVE.L    16+4(SP),D7                   ; D7 = the new point, above 4 saved registers
        MOVE.L    pnLoc(A3),D6                  ; D6 = the start of the line
        TST.L     polySave(A3)
        BEQ.S     DoLine.NOTPOLY                ; no open polygon
        MOVEA.L   thePoly(A4),A1
        MOVEA.L   (A1),A0
        MOVE.W    (A0),D0                       ; D0 = polySize, the first free byte
        CMPI.W    #polyPoints,D0                ; no points at this time?
        BNE.S     DoLine.FIRSTOK
        MOVE.L    D6,0(A0,D0.W)                 ; the first line: also save its start
        ADDQ.W    #4,D0
DoLine.FIRSTOK:
        MOVE.L    D7,0(A0,D0.W)
        ADDQ.W    #4,D0
        MOVE.W    D0,(A0)                       ; the new polySize
        CMP.W     polyMax(A4),D0                ; is the block full?
        BLT.S     DoLine.SIZEOK
        ADDI.W    #$100,polyMax(A4)             ; make it larger by 64 points
        MOVE.L    A1,-(SP)
        MOVE.W    polyMax(A4),-(SP)
        JSR       SetHSize(PC)
DoLine.SIZEOK:
        BRA.S     DoLine.NOTRGN
DoLine.NOTPOLY:
        TST.L     rgnSave(A3)                   ; no open polygon
        BEQ.S     DoLine.NOTRGN                 ; no open region
        MOVE.L    D6,-(SP)
        MOVE.L    D7,-(SP)
        MOVE.L    rgnBuf(A4),-(SP)
        PEA       rgnIndex(A4)
        PEA       rgnMax(A4)
        JSR       ([$1A64.W,ZA0,ZA0.W])         ; trap $AB19: PutLine
DoLine.NOTRGN:
        MOVE.L    D6,-(SP)
        MOVE.L    D7,-(SP)
        JSR       ([$1A28.W,ZA0,ZA0.W])         ; trap $AB0A: DrawLine
        MOVE.L    D7,pnLoc(A3)                  ; the pen always moves
        TST.W     portVersion(A3)               ; negative in a color port
        BPL.S     DoLine.skipFract
        MOVE.W    #-$8000,pnLocHFrac(A3)        ; a line stops at a full pixel: the fraction for text is one half again
DoLine.skipFract:
        MOVEM.L   (SP)+,D6-D7/A3-A4
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS
