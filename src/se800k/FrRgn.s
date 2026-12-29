; FrRgn.s
; Draws the edge of a region
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; FrRgn
;
; Draws the edge of a region. The edge is the region minus a copy of it that InsetRgn made smaller
; by the size of the pen. A rectangular region goes to FrRect, because no temporary region is
; necessary there.
;
; PROCEDURE FrRgn(rgn: RgnHandle; mode: INTEGER; pat: Pattern)
;
; In:    10(SP).L  the region
;        8(SP).W   mode
;        4(SP).L   address of the pattern
;        (A5).L    address of the QuickDraw globals
; Out:   none. If memory is full, NewHandle or SetHSize stops with system error 25.
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:193-243
;---------------------------------------------------------------------------------------------------
FrRgn:
        LINK.W    A6,#0
        MOVEM.L   D7/A3-A4,-(SP)
        MOVEA.L   (A5),A4                       ; QuickDraw globals
        MOVEA.L   (A4),A3                       ; thePort
        TST.W     pnVis(A3)
        BMI.S     FrRgn.exit                    ; the pen is hidden
        MOVEA.L   frgRgn(A6),A0
        MOVEA.L   (A0),A0
        CMPI.W    #rgnData,(A0)                 ; rgnSize 10 = a rectangle
        BNE.S     FrRgn.notRect
        PEA       rgnBBox(A0)
        JSR       FrRect(PC)                    ; gets no mode and no pattern
        BRA.S     FrRgn.exit
FrRgn.notRect:
        CLR.L     -(SP)                         ; space for the result
        JSR       NewRgn(PC)
        MOVE.L    (SP)+,D7                      ; D7 = temporary region
        MOVE.L    frgRgn(A6),-(SP)
        MOVE.L    D7,-(SP)
        JSR       CopyRgn(PC)                   ; temporary region = the region
        MOVE.L    D7,-(SP)
        MOVE.L    pnSize(A3),-(SP)              ; the pen height and width as dv and dh
        JSR       InsetRgn(PC)
        MOVE.L    frgRgn(A6),-(SP)
        MOVE.L    D7,-(SP)
        MOVE.L    D7,-(SP)
        JSR       DiffRgn(PC)                   ; temporary region = the region minus the smaller one
        MOVE.L    D7,-(SP)
        MOVE.W    frgMode(A6),-(SP)
        MOVE.L    frgPat(A6),-(SP)
        JSR       DrawRgn(PC)
        MOVEA.L   D7,A0
        _DisposHandle
FrRgn.exit:
        MOVEM.L   (SP)+,D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$A,SP                        ; remove the arguments
        JMP       (A0)
