; DrawRgn.s
; Draws the area of a region with a mode and a pattern
; $023780-$0237DA
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; DrawRgn                                                                                   $023780
;
; Draws the area of a region with a mode and a pattern. It gives the region to StretchBits as the
; third clip region, with the bounds of the region as the source and the destination rectangle.
;
; PROCEDURE DrawRgn(rgn: RgnHandle; mode: INTEGER; pat: Pattern)
;
; In:    10(SP).L  the region
;        8(SP).W   mode
;        4(SP).L   the pattern, as PushVerb gives it
;        (A5).L    address of the QuickDraw globals
; Out:   none
; Uses:  A0, A1
; Apple: QuickDraw/Regions.a:228-272. Later: it also sets the pattern bit of the mode
;---------------------------------------------------------------------------------------------------
DrawRgn:
        LINK.W    A6,#-drwBounds
        MOVEA.L   dgnRgn(A6),A0
        MOVEA.L   (A0),A0
        ; A copy of the bounds. StretchBits gets the address of the copy, and the region can move.
        MOVE.L    rgnBBox(A0),-drwBounds(A6)    ; top and left
        MOVE.L    rgnBBox+botRight(A0),botRight-drwBounds(A6) ; bottom and right
        MOVEA.L   (A5),A0                       ; QuickDraw globals
        MOVEA.L   (A0),A0                       ; thePort
        TST.W     pnVis(A0)
        BMI.S     DrawRgn.exit                  ; the pen is hidden
        MOVEA.L   A0,A1
        JSR       ([$1A5C.W,ZA0,ZA0.W])         ; trap $AB17: PORTTOMAP. A0 = the bitmap or PixMap of the port
        MOVE.L    A0,-(SP)                      ; source: not used for a pattern
        CLR.L     -(SP)                         ; no mask
        MOVE.L    A0,-(SP)                      ; destination
        PEA       -drwBounds(A6)                ; source rectangle
        CLR.L     -(SP)                         ; no mask rectangle
        PEA       -drwBounds(A6)                ; destination rectangle
        MOVE.W    dgnMode(A6),-(SP)
        MOVE.L    dgnPat(A6),-(SP)
        MOVE.L    clipRgn(A1),-(SP)
        MOVE.L    visRgn(A1),-(SP)
        MOVE.L    dgnRgn(A6),-(SP)
        CLR.W     -(SP)                         ; no source with colors
        JSR       ([$1A9C.W,ZA0,ZA0.W])         ; trap $AB27: StretchBits
DrawRgn.exit:
        UNLK      A6
        RTD       #$A
