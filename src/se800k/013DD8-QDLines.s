; 013DD8-QDLines.s
; QuickDraw: lines (Lines.a, DrawLine.a, PutLine.a)
; $013DD8-$0145EE
;
; This file has the calls for the pen, and it draws lines. It also adds lines to an open polygon or
; region. 0129FC-QDUtil.s explains the port and grafProcs.
;
; THE PEN. The port has its location (pnLoc), its size, mode and pattern, and the level pnVis. The
; pen is a rectangle below and to the right of pnLoc. For example, Line(10,0) with a pen of 2 by 2
; changes 2 rows of 12 pixels. DrawLine draws only with the pattern modes, 8 to 15.
;
; HOW A LINE IS DRAWN. Line changes the distance into a point and continues in LineTo. LineTo calls
; the line routine of the port, or StdLine if grafProcs is 0. StdLine records the line in an open
; picture, and calls DoLine. DoLine does this:
;
;     1. If a polygon is open, it adds the new point to the polygon. For the first line, it adds
;        the start too. If no polygon is open but a region is, PutLine adds the line to the region.
;     2. DrawLine draws the line, if pnVis is not negative.
;     3. The pen moves to the new point, also if HidePen is active.
;
; FrPoly and DrawPoly in 0160F2-QDRegions.s call DoLine directly for the lines of a polygon.
;
; DRAWLINE has 3 methods:
;
;     FASTLINE   horizontal or vertical, a pen of 1 by 1, black or white, one clip rectangle
;     RgnBlt     all other horizontal and vertical lines: they are rectangles
;     DrawSlab   slanted lines, one row at a time
;
; For a slanted line, DrawLine keeps the left and the right edge as Fixed numbers. After each row,
; it adds the slope to them, which is the horizontal change for one row. DrawSlab (0129FC-QDUtil.s)
; draws the row between the edges. If a clip region is not a rectangle, SeekRgn makes its mask for
; each row.
;
; INVERSION POINTS. An open region is a list of points in rgnBuf, each with a vertical and a
; horizontal word. For a pixel, count the points that are not below it and not to its right. If the
; number is odd, the pixel is in the region. Thus a vertical line has no points. PutLine changes a
; slanted line into steps, with 2 points for each step. PutRect, PutOval and PutRgn make the points
; of rectangles, ovals and regions. CloseRgn sorts the list and makes the region from it.
;
; WHERE TO START. Read LineTo, StdLine and DoLine first. Then read PutLine, and then DrawLine. The
; second half of DrawLine starts at DrawLineMask, after the small routine INITONE_DrawLine.
;
; FAULTS. DoLine and PutLine have faults.

;---------------------------------------------------------------------------------------------------
; StdLine                                                                                   $013DD8
;
; The standard routine for lines, the low-level routine below LineTo and Line. It draws a line from
; the pen to a new point and moves the pen there. If a picture is open, it first writes the line
; into the picture.
;
; The picture has 4 opcodes for a line. The routine selects the shortest one. It does not write the
; start if the last line stopped there. It writes a small distance in 2 bytes.
;
; PROCEDURE StdLine(newPt: Point)
;
; In:    4(SP).L  the new point: vertical word, then horizontal word
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Lines.m.a:65-139
;---------------------------------------------------------------------------------------------------
StdLine:
        LINK.W    A6,#0
        MOVEM.L   D5-D7/A3-A4,-(SP)
        JSR       CheckPic(PC)                  ; A4 = the QuickDraw globals, A3 = the port, GT = write the picture
        BLE.S     StdLine.draw                  ; no picture, or a program hid the pen one more time: only draw
        CLR.B     -(SP)                         ; the verb frame: the line uses the size, mode and pattern of the pen
        JSR       PutPicVerb(PC)                ; writes those of them that changed
        ; D7 = the opcode. $20: start and end. Bit 0: no start. Bit 1: the distance in 2 bytes, not
        ; the end point.
        MOVEQ     #$20,D7
        MOVEA.L   picSave(A3),A4
        MOVEA.L   (A4),A4                       ; A4 = the record of the state that the picture has
        MOVE.L    pnLoc(A3),D0
        CMP.L     picPnLoc(A4),D0               ; does the picture stop at the same location?
        BNE.S     StdLine.checkShort            ; no: the start is necessary
        ADDQ.W    #1,D7
StdLine.checkShort:
        MOVE.W    slnNewPt+h(A6),D6             ; D6 = horizontal distance
        SUB.W     D0,D6
        MOVE.W    D6,D0
        EXT.W     D0                            ; does it fit in a signed byte?
        CMP.W     D6,D0
        BNE.S     StdLine.putOpcode             ; no: write all of the point
        MOVE.W    slnNewPt+v(A6),D5
        SUB.W     pnLoc+v(A3),D5                ; D5 = vertical distance
        MOVE.W    D5,D0
        EXT.W     D0
        CMP.W     D5,D0
        BNE.S     StdLine.putOpcode             ; no: write all of the point
        ADDQ.W    #2,D7
StdLine.putOpcode:
        MOVE.B    D7,-(SP)
        JSR       PutPicByte(PC)
        ROR.W     #1,D7                         ; bit 0 goes to carry
        BCS.S     StdLine.putEnd                ; no start
        MOVE.L    pnLoc(A3),-(SP)
        JSR       PutPicLong(PC)
StdLine.putEnd:
        ROR.W     #1,D7                         ; bit 1 goes to carry
        BCS.S     StdLine.putShort              ; only the distance
        MOVE.L    slnNewPt(A6),-(SP)
        JSR       PutPicLong(PC)
        BRA.S     StdLine.update
StdLine.putShort:
        MOVE.B    D6,-(SP)                      ; horizontal distance first
        JSR       PutPicByte(PC)
        MOVE.B    D5,-(SP)
        JSR       PutPicByte(PC)
StdLine.update:
        MOVEA.L   picSave(A3),A4                ; load it again: the block can move when the picture becomes larger
        MOVEA.L   (A4),A4
        MOVE.L    slnNewPt(A6),picPnLoc(A4)     ; the next line can start here
StdLine.draw:
        MOVE.L    slnNewPt(A6),-(SP)
        JSR       DoLine(PC)
        MOVEM.L   (SP)+,D5-D7/A3-A4
        UNLK      A6
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS

;---------------------------------------------------------------------------------------------------
; LineTo                                                                                    $013E6A
;
; Draws a line from the pen to a point and moves the pen there. The work is in the line routine of
; the port, or in StdLine if grafProcs of the port is nil.
;
; PROCEDURE LineTo(h, v: INTEGER)
;
; In:    6(SP).W  horizontal coordinate
;        4(SP).W  vertical coordinate
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Lines.m.a:143-158
;---------------------------------------------------------------------------------------------------
LineTo:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.L    grafProcs(A0),D0              ; sets Z if it is nil
        ; JStdLine is the entry of _StdLine in the trap table. Thus a patch of that trap also works
        ; here. MOVEA does not change Z.
        MOVEA.L   JStdLine,A0
        BEQ.S     LineTo.go                     ; use the standard routine
        MOVEA.L   D0,A0
        MOVEA.L   lineProc(A0),A0
LineTo.go:
        JMP       (A0)                          ; the argument stays on the stack: the routine goes back to the caller of LineTo

;---------------------------------------------------------------------------------------------------
; Line                                                                                      $013E80
;
; Draws a line from the pen. The arguments give the distance to its end. The routine changes the
; distance on the stack into a point, and continues as LineTo.
;
; PROCEDURE Line(dh, dv: INTEGER)
;
; In:    6(SP).W  horizontal distance
;        4(SP).W  vertical distance
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Lines.m.a:161-176
;---------------------------------------------------------------------------------------------------
Line:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.W    pnLoc+h(A0),D0
        ADD.W     D0,6(SP)
        MOVE.W    pnLoc+v(A0),D0
        ADD.W     D0,4(SP)
        JMP       LineTo(PC)

;---------------------------------------------------------------------------------------------------
; MoveTo                                                                                    $013E98
;
; Moves the pen to a point. It does not draw.
;
; PROCEDURE MoveTo(h, v: INTEGER)
;
; In:    6(SP).W  horizontal coordinate
;        4(SP).W  vertical coordinate
; Out:   none
; Uses:  A0, A1
; Apple: QuickDraw/Classic/Lines.m.a:180-192
;---------------------------------------------------------------------------------------------------
MoveTo:
        MOVEA.L   (SP)+,A0
        MOVEA.L   (A5),A1
        MOVEA.L   (A1),A1                       ; A1 = the port
        ; Pascal pushes h first and v last. Thus the 2 words on the stack make a Point.
        MOVE.L    (SP)+,pnLoc(A1)
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; MOVE                                                                                      $013EA4
;
; Moves the pen by a distance. It does not draw.
;
; PROCEDURE Move(dh, dv: INTEGER)
;
; In:    6(SP).W  horizontal distance
;        4(SP).W  vertical distance
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Classic/Lines.m.a:196-212
; Map:   MOVE and MOOV
;---------------------------------------------------------------------------------------------------
MOVE:
MOOV:
        MOVEA.L   (SP)+,A0
        MOVE.W    (SP)+,D0                      ; vertical
        MOVE.W    (SP)+,D1                      ; horizontal
        MOVEA.L   (A5),A1
        MOVEA.L   (A1),A1
        ADD.W     D0,pnLoc+v(A1)
        ADD.W     D1,pnLoc+h(A1)
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; DoLine                                                                                    $013EB8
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
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/Lines.m.a:216-270
;---------------------------------------------------------------------------------------------------
DoLine:
        MOVEM.L   D6-D7/A3-A4,-(SP)
        MOVEA.L   (A5),A4                       ; A4 = the QuickDraw globals
        MOVEA.L   (A4),A3                       ; A3 = the port
        MOVE.L    16+4(SP),D7                   ; D7 = the new point, above 4 saved registers
        MOVE.L    pnLoc(A3),D6                  ; D6 = the start of the line
        TST.L     polySave(A3)
        BEQ.S     DoLine.noPoly                 ; no open polygon
        MOVEA.L   thePoly(A4),A1
        MOVEA.L   (A1),A0
        MOVE.W    (A0),D0                       ; D0 = polySize, the first free byte
        CMPI.W    #polyPoints,D0                ; no points at this time?
        BNE.S     DoLine.putPoint
        MOVE.L    D6,0(A0,D0.W)                 ; the first line: also save its start
        ADDQ.W    #4,D0
DoLine.putPoint:
        MOVE.L    D7,0(A0,D0.W)
        ADDQ.W    #4,D0
        MOVE.W    D0,(A0)                       ; the new polySize
        CMP.W     polyMax(A4),D0                ; is the block full?
        BLT.S     DoLine.toDraw
        ADDI.W    #$100,polyMax(A4)             ; make it larger by 64 points
        MOVE.L    A1,-(SP)
        MOVE.W    polyMax(A4),-(SP)
        JSR       SetHSize(PC)
DoLine.toDraw:
        BRA.S     DoLine.draw
DoLine.noPoly:
        TST.L     rgnSave(A3)
        BEQ.S     DoLine.draw                   ; no open region
        MOVE.L    D6,-(SP)
        MOVE.L    D7,-(SP)
        MOVE.L    rgnBuf(A4),-(SP)
        PEA       rgnIndex(A4)
        PEA       rgnMax(A4)
        JSR       PutLine(PC)                   ; add the inversion points of the line
DoLine.draw:
        MOVE.L    D6,-(SP)
        MOVE.L    D7,-(SP)
        JSR       DrawLine(PC)
        MOVE.L    D7,pnLoc(A3)                  ; the pen always moves
        MOVEM.L   (SP)+,D6-D7/A3-A4
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS

;---------------------------------------------------------------------------------------------------
; HidePen                                                                                   $013F30
;
; Hides the pen: lowers the level pnVis of the port by 1. While pnVis is negative, the standard
; routines do not draw in the port. CopyMask does not examine pnVis.
;
; PROCEDURE HidePen
;
; Out:   none
; Uses:  D0, A0
; Apple: QuickDraw/Classic/Lines.m.a:274-281
;
;---------------------------------------------------------------------------------------------------
HidePen:
        MOVEQ     #-1,D0
        BRA.S     ChangePnVis

;---------------------------------------------------------------------------------------------------
; ShowPen                                                                                   $013F34
;
; Shows the pen again: increases the level pnVis of the port by 1. Each ShowPen balances one
; HidePen. The level can become more than 0.
;
; PROCEDURE ShowPen
;
; Out:   none
; Uses:  D0, A0
; Apple: QuickDraw/Classic/Lines.m.a:289-293
;---------------------------------------------------------------------------------------------------
ShowPen:
        MOVEQ     #1,D0
ChangePnVis:
        MOVEA.L   (A5),A0                       ; HidePen continues here, with -1 in D0
        MOVEA.L   (A0),A0
        ADD.W     D0,pnVis(A0)
        RTS

;---------------------------------------------------------------------------------------------------
; GetPenState                                                                               $013F40
;
; Copies the location, size, mode and pattern of the pen from the port to a record of the caller. It
; uses the code of SetPenState.
;
; PROCEDURE GetPenState(VAR pnState: PenState)
;
; In:    4(SP).L  address of the PenState record
; Out:   the record has the state
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Lines.m.a:297-305
;---------------------------------------------------------------------------------------------------
GetPenState:
        MOVEQ     #1,D0                         ; copy from the port
        BRA.S     CopyPenState

;---------------------------------------------------------------------------------------------------
; SetPenState                                                                               $013F44
;
; Sets the location, size, mode and pattern of the pen from a record of the caller.
;
; PROCEDURE SetPenState(pnState: PenState)
;
; In:    4(SP).L  address of the PenState record
; Out:   none
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Lines.m.a:307-324
;---------------------------------------------------------------------------------------------------
SetPenState:
        CLR.W     D0                            ; copy to the port
CopyPenState:
        MOVEA.L   (A5),A0                       ; GetPenState continues here, with 1 in D0
        MOVEA.L   (A0),A0
        ; The fields of the port from pnLoc to pnPat have the same order as a PenState record. Thus
        ; one copy of 18 bytes is sufficient.
        LEA       pnLoc(A0),A0
        MOVEA.L   4(SP),A1
        TST.W     D0                            ; which direction?
        BNE.S     SetPenState.copy
        EXG       A0,A1                         ; to the port: the port is the destination
SetPenState.copy:
        MOVE.L    (A0)+,(A1)+                   ; pnLoc
        MOVE.L    (A0)+,(A1)+                   ; pnSize
        MOVE.W    (A0)+,(A1)+                   ; pnMode
        MOVE.L    (A0)+,(A1)+                   ; pnPat, 8 bytes
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS

;---------------------------------------------------------------------------------------------------
; GetPen                                                                                    $013F66
;
; Gives the location of the pen, in the local coordinates of the port.
;
; PROCEDURE GetPen(VAR pt: Point)
;
; In:    4(SP).L  address of the result
; Out:   the point at that address
; Uses:  A0, A1
; Apple: QuickDraw/Classic/Lines.m.a:328-339
;---------------------------------------------------------------------------------------------------
GetPen:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVEA.L   4(SP),A1
        MOVE.L    pnLoc(A0),(A1)
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS

;---------------------------------------------------------------------------------------------------
; PenSize                                                                                   $013F76
;
; Sets the width and the height of the pen.
;
; PROCEDURE PenSize(width, height: INTEGER)
;
; In:    6(SP).W  width
;        4(SP).W  height
; Out:   none
; Uses:  A0
; Apple: QuickDraw/Classic/Lines.m.a:343-353
;---------------------------------------------------------------------------------------------------
PenSize:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.L    4(SP),pnSize(A0)              ; the 2 words on the stack have the form of a Point: height, then width
        MOVE.L    (SP)+,(SP)                    ; remove the arguments
        RTS

;---------------------------------------------------------------------------------------------------
; PenMode                                                                                   $013F84
;
; Sets the transfer mode of the pen. DrawLine draws only with the pattern modes 8 to 15.
;
; PROCEDURE PenMode(mode: INTEGER)
;
; In:    4(SP).W  the mode
; Out:   none
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Lines.m.a:357-365
;---------------------------------------------------------------------------------------------------
PenMode:
        MOVEQ     #pnMode,D0
        JMP       PortWord(PC)                  ; PortWord puts the argument at this offset in the port

;---------------------------------------------------------------------------------------------------
; PenPat                                                                                    $013F8A
;
; Sets the pattern of the pen.
;
; PROCEDURE PenPat(pat: Pattern)
;
; In:    4(SP).L  address of the 8 bytes of the pattern
; Out:   none
; Uses:  A0, A1
; Apple: QuickDraw/Classic/Lines.m.a:369-382
;---------------------------------------------------------------------------------------------------
PenPat:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        LEA       pnPat(A0),A0
        MOVEA.L   4(SP),A1
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS

;---------------------------------------------------------------------------------------------------
; PenNormal                                                                                 $013F9E
;
; Sets the pen to its usual state: 1 by 1 pixel, mode patCopy, black. The location does not change.
;
; PROCEDURE PenNormal
;
; Out:   none
; Uses:  D0, A0
; Apple: QuickDraw/Classic/Lines.m.a:386-399
;---------------------------------------------------------------------------------------------------
PenNormal:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.L    #$10001,pnSize(A0)            ; 1 by 1
        MOVE.W    #patCopy,pnMode(A0)
        MOVEQ     #-1,D0                        ; all bits 1: black
        MOVE.L    D0,pnPat(A0)
        MOVE.L    D0,pnPat+4(A0)
        RTS

;---------------------------------------------------------------------------------------------------
; DrawLine                                                                                  $013FBC
;
; Draws a line with the size, mode and pattern of the pen, in the clip region and the visible region
; of the port. It does not move the pen, and it changes no register but A0.
;
; There are 3 procedures. A horizontal or vertical line of 1 pixel in black or white, with one clip
; rectangle, goes to FASTLINE. Other horizontal and vertical lines are rectangles for RgnBlt. A
; slanted line becomes one horizontal slab for each row: the routine adds the slope to the 2 edges
; of the slab and calls DrawSlab for each row.
;
; In:    8(SP).L  one end of the line, in local coordinates
;        4(SP).L  the other end
; Out:   none
; Uses:  A0
; Apple: QuickDraw/Classic/DrawLine.m.a:42-560
;---------------------------------------------------------------------------------------------------
DrawLine:
        LINK.W    A6,#-dlFrameSize
        MOVEM.L   D0-D7/A1-A5,-(SP)
        MOVE.L    SP,-dlSaveSP(A6)              ; the masks go below, with different sizes
        MOVE.L    A5,-dlSaveA5(A6)
        MOVEA.L   (A5),A0
        MOVE.L    wideOpen(A0),-dlWideOpen(A6)
        MOVEA.L   (A0),A3                       ; A3 = the port
        TST.W     pnVis(A3)
        BLT.W     DrawLineExit                  ; HidePen is active
        MOVE.L    A3,-dlPort(A6)
        ; Draw only with the pattern modes, 8 to 15.
        MOVEQ     #-8,D0
        AND.W     pnMode(A3),D0
        CMPI.W    #patCopy,D0
        BNE.W     DrawLineExit
        ; ColorMap changes the mode and the pattern on the stack, if the port draws only one of the
        ; colors.
        MOVE.W    pnMode(A3),-(SP)
        PEA       pnPat(A3)
        TST.W     colrBit(A3)
        BMI.S     DrawLine.colorDone            ; no color separation
        JSR       ColorMap(PC)
DrawLine.colorDone:
        MOVE.L    (SP)+,-dlPat(A6)
        MOVE.W    (SP)+,-dlMode(A6)
        MOVEA.L   A3,A5                         ; A5 = the port, until DrawLine calls a routine that uses the globals
        MOVEA.L   clipRgn(A5),A2                ; A2 = the clip region
        MOVEA.L   (A2),A2
        MOVEA.L   visRgn(A5),A3                 ; A3 = the visible region
        MOVEA.L   (A3),A3
        ; Calculate the rectangle around the line: sort the ends in each direction, then add the pen
        ; size to the bottom and the right side.
        MOVEM.W   dlEnds(A6),D1-D4
        CMP.W     D3,D1
        BLE.S     DrawLine.vertSorted
        EXG       D1,D3
DrawLine.vertSorted:
        CMP.W     D4,D2
        BLE.S     DrawLine.horizSorted
        EXG       D2,D4
DrawLine.horizSorted:
        ADD.W     pnSize+h(A5),D4
        ADD.W     pnSize+v(A5),D3
        MOVEM.W   D1-D4,-dlLineRect(A6)
        ; The line can show only where this rectangle, the bitmap and the boxes of the 2 regions
        ; intersect.
        PEA       -dlLineRect(A6)
        PEA       portBounds(A5)
        PEA       rgnBBox(A2)
        PEA       rgnBBox(A3)
        MOVE.W    #4,-(SP)
        PEA       -dlMinRect(A6)
        JSR       RSect(PC)
        BEQ.W     DrawLineExit                  ; no part shows
        ; Hide the cursor if it touches the area. The code puts back the A5 of the application for
        ; the call, but ShieldCursor of this ROM does not use it.
        PEA       -dlMinRect(A6)
        MOVE.L    portBounds(A5),-(SP)
        MOVEA.L   -dlSaveA5(A6),A5
        JSR       ShieldCursor(PC)
        MOVEA.L   -dlPort(A6),A5
        ; Is this the fast condition? one clip rectangle and a pattern that is fully black or white.
        CLR.B     -dlFast(A6)
        CMPI.W    #rgnData,(A2)                 ; size 10: the clip region is a rectangle
        BNE.S     DrawLine.notFast
        CMPI.W    #rgnData,(A3)
        BEQ.S     DrawLine.checkPattern
        MOVE.L    visRgn(A5),-(SP)
        PEA       -dlMinRect(A6)
        JSR       TrimRect(PC)                  ; is the visible region a rectangle in this area?
        BLT.W     DrawLineDone                  ; LT: no part shows
        BGT.S     DrawLine.notFast              ; GT: not a rectangle
DrawLine.checkPattern:
        MOVEA.L   -dlPat(A6),A0
        MOVE.L    (A0)+,D0
        CMP.L     (A0)+,D0
        BNE.S     DrawLine.notFast              ; the first 4 bytes are not equal to the last 4
        NOT.L     D0
        BEQ.S     DrawLine.isFast               ; black
        NOT.L     D0
        BNE.S     DrawLine.notFast              ; not white
        EORI.W    #notPatCopy-patCopy,-dlMode(A6) ; white is the same as black in the inverted mode
DrawLine.isFast:
        ST        -dlFast(A6)
        MOVEQ     #7,D0
        AND.W     -dlMode(A6),D0
        MOVE.B    DrawLine.fastModes(PC,D0.W),D0
        BMI.W     DrawLineDone                  ; this mode changes no pixel
        MOVE.W    D0,-dlMode(A6)
        BRA.S     DrawLine.notFast
DrawLine.6:
DrawLine.fastModes:
        DC.B      0                             ; patCopy: black
        DC.B      0                             ; patOr: black
        DC.B      1                             ; patXor: invert
        DC.B      2                             ; patBic: white
        DC.B      2                             ; notPatCopy: white
        DC.B      $FF,$FF,$FF                   ; notPatOr, notPatXor, notPatBic: no change
        ; Select the procedure: horizontal or vertical, or slanted.
DrawLine.notFast:
        MOVEM.W   dlEnds(A6),D1-D4
        CMP.W     D2,D4
        BEQ.S     DrawLine.straight             ; vertical, or only one point
        CMP.W     D1,D3
        BGT.S     DrawLine.slanted              ; slanted, in the correct sequence
        BLT.S     DrawLine.swapEnds             ; slanted, the second end is above the first
DrawLine.straight:
        TST.B     -dlFast(A6)
        BEQ.S     DrawLine.rectangle
        CMPI.L    #$10001,pnSize(A5)            ; 1 by 1?
        BEQ.W     FASTLINE
        ; The line is a rectangle. Give RgnBlt the mode and pattern of the port, because it calls
        ; ColorMap again.
DrawLine.rectangle:
        PEA       portBits(A5)                  ; source bitmap = destination bitmap
        MOVE.L    (SP),-(SP)
        PEA       -dlMinRect(A6)                ; source rectangle = destination rectangle
        MOVE.L    (SP),-(SP)
        MOVE.W    pnMode(A5),-(SP)
        PEA       pnPat(A5)
        MOVE.L    clipRgn(A5),-(SP)
        MOVE.L    visRgn(A5),-(SP)
        MOVE.L    -dlWideOpen(A6),-(SP)
        MOVEA.L   -dlSaveA5(A6),A5
        JSR       RgnBlt(PC)
        BRA.W     DrawLineDone
        ; The line is slanted. D1, D2 = the top end, D3, D4 = the bottom end. The next 2 tests never
        ; stop the line, because RSect found an intersection with the same box before.
DrawLine.swapEnds:
        EXG       D1,D3
        EXG       D2,D4
DrawLine.slanted:
        MOVE.W    D3,D0
        ADD.W     pnSize+v(A5),D0
        CMP.W     rgnBBox+top(A2),D0
        BLE.W     DrawLineDone
        CMP.W     rgnBBox+bottom(A2),D1
        BGE.W     DrawLineDone
        ; Start the 2 edges. Left edge = the top end + 1/2. Right edge = left edge + the pen width.
        MOVE.W    D2,-dlLeftEdge(A6)
        MOVE.W    #-$8000,2-dlLeftEdge(A6)      ; the fraction 1/2
        MOVE.L    -dlLeftEdge(A6),-dlRightEdge(A6)
        MOVE.W    pnSize+h(A5),D0
        BLE.W     DrawLineDone                  ; no width: do not draw
        ADD.W     D0,-dlRightEdge(A6)
        MOVE.W    pnSize+v(A5),D6
        BLE.W     DrawLineDone                  ; no height: do not draw
        ; Slope = horizontal distance / vertical distance, a Fixed number. D7 = slope.
        CLR.L     -(SP)                         ; space for the result
        MOVE.W    D4,-(SP)
        SUB.W     D2,(SP)
        MOVE.W    D3,-(SP)
        SUB.W     D1,(SP)
        _FixRatio
        MOVE.L    (SP)+,D7
        MOVE.L    D7,-dlSlope(A6)
        ; D6 = pen height * slope, the horizontal distance between the edges at the top and at the
        ; bottom of the pen.
        CLR.L     -(SP)
        CLR.W     -(SP)                         ; the pen height as a Fixed number: the fraction is 0
        MOVE.W    D6,-(SP)
        MOVE.L    D7,-(SP)
        _FixMul
        MOVE.L    (SP)+,D6
        ; Add slope/2, to use the center of the row. Then move one edge by the pen height, because
        ; the bottom of the pen draws that edge. Thus a pen of 1 by 1 gives 1 pixel in each row of a
        ; steep line. In a flat line, it gives as many pixels in each row as the slope.
        MOVE.L    D7,D0
        ASR.L     #1,D0
        ADD.L     D0,-dlLeftEdge(A6)
        ADD.L     D0,-dlRightEdge(A6)
        TST.L     D7
        BMI.S     DrawLine.toLeft               ; the line goes to the left
        SUB.L     D6,-dlLeftEdge(A6)
        CMPI.L    #$10000,D7                    ; $10000 = 1.0
        BGE.S     DrawLine.flatRight            ; flat: more than 1 pixel for each row
        ADD.L     D7,-dlLeftEdge(A6)
        BRA.S     DrawLine.edgesReady
DrawLine.flatRight:
        SUBQ.W    #1,-dlRightEdge(A6)           ; subtract 1 pixel from the integer part
        BRA.S     DrawLine.edgesReady
DrawLine.toLeft:
        SUB.L     D6,-dlRightEdge(A6)
        CMPI.L    #-$10000,D7                   ; -1.0
        BLT.S     DrawLine.flatLeft
        ADD.L     D7,-dlRightEdge(A6)
        BRA.S     DrawLine.edgesReady
DrawLine.flatLeft:
        ADDQ.W    #1,-dlLeftEdge(A6)
        ; If rows at the top do not show, move the edges to the first row that shows. D5 = slope *
        ; number of hidden rows, a multiplication of 32 by 16 bits in 2 steps.
DrawLine.edgesReady:
        MOVEM.W   -dlMinRect(A6),D1-D4
        CMP.W     -dlLineRect(A6),D1
        BEQ.S     DrawLine.topReady             ; all rows at the top show
        MOVE.W    D1,D0
        SUB.W     -dlLineRect(A6),D0            ; D0 = number of hidden rows
        MOVE.L    D7,D5
        SWAP      D5
        MULS.W    D0,D5                         ; the integer part, signed
        SWAP      D5
        CLR.W     D5
        MOVE.L    D7,D6
        MULU.W    D0,D6                         ; the fraction
        ADD.L     D6,D5
        ADD.L     D5,-dlLeftEdge(A6)
        ADD.L     D5,-dlRightEdge(A6)
        ; The mask starts at a word boundary of the bitmap.
DrawLine.topReady:
        MOVE.W    left-dlMinRect(A6),D2
        SUB.W     portBounds+left(A5),D2
        ANDI.W    #$FFF0,D2
        ADD.W     portBounds+left(A5),D2
        MOVE.W    D2,-dlBufLeft(A6)
        TST.B     -dlFast(A6)
        BNE.W     DrawLineSlabs                 ; no mask is necessary
        ; Make the mask for one row on the stack, all bits 0.
        MOVE.W    right-dlMinRect(A6),D0
        SUB.W     D2,D0
        LSR.W     #5,D0                         ; 32 pixels for each long
        MOVE.W    D0,-dlBufSize(A6)
DrawLine.clearMask:
        CLR.L     -(SP)
        DBF       D0,DrawLine.clearMask
        MOVE.L    SP,-dlMaskBuf(A6)
        ; Prepare a state record for each region that is not a rectangle. For a rectangle, the
        ; record gives no row with a change.
        CLR.W     D5                            ; D5 = the flags of the 2 regions
        MOVE.W    #-$7FFF,thisV-dlClipState(A6)
        MOVE.W    #$7FFF,nextV-dlClipState(A6)
        CMPI.W    #rgnData,(A2)
        BEQ.S     DrawLine.clipReady            ; a rectangle
        ADDQ.W    #2,D5
        MOVEA.L   A2,A0
        LEA       -dlClipState(A6),A1
        BSR.S     INITONE_DrawLine              ; makes a mask for this region on the stack
DrawLine.clipReady:
        MOVE.W    #-$7FFF,thisV-dlVisState(A6)
        MOVE.W    #$7FFF,nextV-dlVisState(A6)
        CMPI.W    #rgnData,(A3)
        BEQ.S     DrawLineMask                  ; a rectangle
        ADDQ.W    #4,D5
        MOVEA.L   A3,A0
        LEA       -dlVisState(A6),A1
        PEA       DrawLineMask(PC)              ; the return address for INITONE_DrawLine, which follows

;---------------------------------------------------------------------------------------------------
; INITONE_DrawLine                                                                          $014246
;
; Prepares the state record of one region for DrawLine. InitRgn makes a mask on the stack and does
; not remove it. Thus this routine cannot have a frame, and it enters InitRgn with a jump.
;
; The second half of DrawLine comes after it. DrawLine calls the routine for the clip region. For
; the visible region it only pushes a return address and runs into the routine.
;
; In:    A0.L  the region
;        A1.L  the state record
;        A6    the frame of DrawLine
; Out:   SP    lower by the size of the mask
; Uses:  D0-D2, A0
; Apple: QuickDraw/Classic/DrawLine.m.a:426-429
;---------------------------------------------------------------------------------------------------
INITONE_DrawLine:
        MOVE.W    left-dlMinRect(A6),D0
        MOVE.W    right-dlMinRect(A6),D1
        MOVE.W    -dlBufLeft(A6),D2
        JMP       InitRgn(PC)
DrawLineMask:
        ; DrawLine continues. If the 2 regions are rectangles, the mask is the same for all rows:
        ; set its bits from the left to the right side of dlMinRect.
        MOVE.W    D5,-dlRgnFlags(A6)
        BNE.S     DrawLineSlabs                 ; SEEKMASK_DrawLine makes the mask for each row
        MOVEA.L   -dlMaskBuf(A6),A0
        MOVE.W    left-dlMinRect(A6),D3
        SUB.W     -dlBufLeft(A6),D3
        MOVE.W    right-dlMinRect(A6),D4
        SUB.W     -dlBufLeft(A6),D4
        JSR       XorSlab(PC)                   ; the mask was 0, thus XorSlab sets the bits
DrawLineSlabs:
        ; Calculate the address of the first word in the bitmap. D2 = dlBufLeft.
        MOVE.W    top-dlMinRect(A6),D1
        SUB.W     portBounds+top(A5),D1
        MULU.W    portBits+rowBytes(A5),D1
        ADD.L     portBits+baseAddr(A5),D1
        SUB.W     portBounds+left(A5),D2
        LSR.W     #3,D2                         ; 8 pixels for each byte
        EXT.L     D2
        ADD.L     D2,D1
        MOVE.L    D1,-dlDstLeft(A6)
        ; Make the horizontal coordinates relative to the start of the mask.
        MOVE.W    -dlBufLeft(A6),D1
        SUB.W     D1,-dlLeftEdge(A6)
        SUB.W     D1,-dlRightEdge(A6)
        SUB.W     D1,left-dlMinRect(A6)
        SUB.W     D1,right-dlMinRect(A6)
        TST.B     -dlFast(A6)
        BEQ.S     INITONE_DrawLine.general      ; with masks and a pattern
        ; The fast loop, without a mask or a pattern. DrawSlab clips each slab to the rectangle at
        ; A3.
        MOVE.W    -dlMode(A6),D2
        JSR       FastSlabMode(PC)              ; A4 = the code for this mode
        LEA       MASKTAB(PC),A0
        LEA       -dlMinRect(A6),A3
        MOVE.L    -dlSlope(A6),D7
        MOVE.W    portBits+rowBytes(A5),D6
        MOVEA.L   -dlDstLeft(A6),A5
        MOVE.W    bottom-dlMinRect(A6),D5
        SUB.W     top-dlMinRect(A6),D5
        SUBQ.W    #1,D5                         ; D5 = number of rows, minus 1 for DBF
INITONE_DrawLine.fastRow:
        MOVE.W    -dlLeftEdge(A6),D1            ; only the integer part
        MOVE.W    -dlRightEdge(A6),D2
        MOVEA.L   A5,A1
        JSR       DrawSlab(PC)
        ADDA.W    D6,A5                         ; the next row
        ADD.L     D7,-dlLeftEdge(A6)
        ADD.L     D7,-dlRightEdge(A6)
        DBF       D5,INITONE_DrawLine.fastRow
        BRA.W     DrawLineDone
        ; The general loop. First expand the pattern to 16 longs, one for each row. PatExpand
        ; inverts it if bit 2 of the mode is 1.
INITONE_DrawLine.general:
        MOVE.W    -dlMode(A6),D2
        JSR       SlabMode(PC)                  ; A4 = the code for this mode
        MOVEQ     #0,D7
        MOVE.W    -dlMode(A6),D2
        BCLR      #2,D2
        BEQ.S     INITONE_DrawLine.expand
        NOT.L     D7                            ; D7 = -1: invert
INITONE_DrawLine.expand:
        MOVE.W    portBounds+left(A5),D2
        MOVEA.L   -dlPat(A6),A0
        LEA       -dlPatBuf(A6),A1              ; the 16 longs directly below A6
        MOVEA.L   -dlSaveA5(A6),A5
        JSR       PatExpand(PC)
        MOVEA.L   -dlPort(A6),A5
        ; D7 = the offset of the row in the pattern. It comes from the local coordinate, thus the
        ; pattern does not depend on the start of the line.
        MOVEQ     #$F,D7
        AND.W     top-dlMinRect(A6),D7
        LSL.W     #2,D7
        LEA       -dlMinRect(A6),A3
        MOVE.W    portBits+rowBytes(A5),D5
        MOVEA.L   -dlDstLeft(A6),A5
        MOVE.L    -dlSlope(A6),D4
        MOVE.W    top-dlMinRect(A6),-dlVert(A6)
INITONE_DrawLine.nextRow:
        BSR.S     SEEKMASK_DrawLine             ; makes the mask for this row
        MOVE.L    -dlPatBuf(A6,D7.W),D6         ; D6 = the pattern for this row
        MOVE.W    -dlLeftEdge(A6),D1
        MOVE.W    -dlRightEdge(A6),D2
        LEA       MASKTAB(PC),A0
        MOVEA.L   A5,A1
        MOVEA.L   -dlMaskBuf(A6),A2
        JSR       DrawSlab(PC)
        ADDQ.W    #4,D7
        ANDI.W    #$3F,D7                       ; after 16 rows, the pattern starts again
        ADDA.W    D5,A5                         ; the next row
        ADD.L     D4,-dlLeftEdge(A6)
        ADD.L     D4,-dlRightEdge(A6)
        ADDQ.W    #1,-dlVert(A6)
        MOVE.W    -dlVert(A6),D0
        CMP.W     bottom-dlMinRect(A6),D0
        BLT.S     INITONE_DrawLine.nextRow
DrawLineDone:
        MOVEA.L   -dlSaveA5(A6),A5              ; balances ShieldCursor
        JSR       ShowCursor(PC)
DrawLineExit:
        MOVEA.L   -dlSaveSP(A6),SP              ; removes the masks
        MOVEM.L   (SP)+,D0-D7/A1-A5
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP                         ; remove the 2 points
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SEEKMASK_DrawLine                                                                         $014390
;
; Makes the mask for the row dlVert: the pixels that are in the clip region and in the visible
; region. The table selects one of 4 cases, thus a region that is a rectangle uses no time.
;
; In:    A6    the frame of DrawLine
; Out:   dlMaskBuf(A6)  address of the mask
; Uses:  D0, D1, A0-A2
; Apple: QuickDraw/Classic/DrawLine.m.a:569-615
;---------------------------------------------------------------------------------------------------
SEEKMASK_DrawLine:
        MOVE.W    -dlVert(A6),D0                ; D0 = the row, for SeekRgn
        MOVE.W    -dlRgnFlags(A6),D1
        MOVE.W    SEEKMASK_DrawLine.cases(PC,D1.W),D1
SeekMaskJump:
        JMP       SEEKMASK_DrawLine.cases(PC,D1.W)
SEEKMASK_DrawLine.1:
SEEKMASK_DrawLine.cases:
        DC.W      SeekMaskNone-SEEKMASK_DrawLine.cases ; the 2 regions are rectangles
        DC.W      SeekMaskClip-SEEKMASK_DrawLine.cases ; a mask only for the clip region
        DC.W      SeekMaskVis-SEEKMASK_DrawLine.cases ; a mask only for the visible region
        DC.W      SeekMaskBoth-SEEKMASK_DrawLine.cases ; masks for the 2 regions
SeekMaskClip:
        LEA       -dlClipState(A6),A1
        ; Only one region: use its mask directly, and do not copy it.
SEEKMASK_DrawLine.oneRegion:
        JSR       SeekRgn(PC)
        MOVE.L    scanBuf(A1),-dlMaskBuf(A6)
SeekMaskNone:
        RTS                                     ; the mask from DrawLineMask is correct for all rows
SeekMaskVis:
        LEA       -dlVisState(A6),A1
        BRA.S     SEEKMASK_DrawLine.oneRegion
SeekMaskBoth:
        ; The 2 regions: the mask is the AND of the 2 masks.
        LEA       -dlClipState(A6),A1
        JSR       SeekRgn(PC)
        LEA       -dlVisState(A6),A1
        JSR       SeekRgn(PC)
        MOVEA.L   scanBuf-dlClipState(A6),A0
        MOVEA.L   scanBuf-dlVisState(A6),A1
        MOVEA.L   -dlMaskBuf(A6),A2
        MOVE.W    -dlBufSize(A6),D1
SEEKMASK_DrawLine.andLong:
        MOVE.L    (A0)+,D0
        AND.L     (A1)+,D0
        MOVE.L    D0,(A2)+
        DBF       D1,SEEKMASK_DrawLine.andLong
        RTS
FASTLINE:
        ; The end of DrawLine: a horizontal or vertical line of 1 pixel, black, inverted or white,
        ; in one rectangle. First the horizontal line.
        CMP.W     D1,D3                         ; horizontal or vertical?
        BNE.W     SEEKMASK_DrawLine.vertical
        BSR.W     HVSETUP                       ; A4 = the first word, D0 = 2 * the bit in it, D1 = its word number
        MOVE.W    maskTabLeft(A0,D0.W),D6       ; D6 = the mask for the first word
        MOVE.W    right-dlMinRect(A6),D2
        SUB.W     portBounds+left(A5),D2
        MOVE.W    D2,D0
        ANDI.W    #$F,D0
        ADD.W     D0,D0
        MOVE.W    0(A0,D0.W),D3                 ; D3 = the mask for the last word
        LSR.W     #4,D2                         ; D2 = number of the last word
        CMPI.W    #1,-dlMode(A6)
        BLT.S     SEEKMASK_DrawLine.black       ; black
        BEQ.S     SEEKMASK_DrawLine.invert      ; invert
        ; White: clear the bits. First the part of the first word, then the full words, then the
        ;        part of the last word. If there is an odd number of full words, one word goes
        ;        first. The loop clears 2 longs in each turn. It can start in its middle.
        NOT.W     D6
        NOT.W     D3
        SUB.W     D1,D2                         ; D2 = number of words after the first
        BEQ.S     SEEKMASK_DrawLine.clearLast   ; only one word
        AND.W     D6,(A4)+
        MOVEQ     #0,D6                         ; D6 = 0: the first mask has no more effect
        SUBQ.W    #1,D2
        BEQ.S     SEEKMASK_DrawLine.clearLast   ; no full words
        LSR.W     #1,D2                         ; D2 = number of longs, carry = one more word
        BCC.S     SEEKMASK_DrawLine.clearOne    ; even: 1 long or more
        MOVE.W    D6,(A4)+
        SUBQ.W    #1,D2
        BRA.S     SEEKMASK_DrawLine.clearMore
SEEKMASK_DrawLine.clearTwo:
        MOVE.L    D6,(A4)+
SEEKMASK_DrawLine.clearOne:
        MOVE.L    D6,(A4)+
        SUBQ.W    #2,D2
SEEKMASK_DrawLine.clearMore:
        BGT.S     SEEKMASK_DrawLine.clearTwo    ; 2 longs or more stay
        BEQ.S     SEEKMASK_DrawLine.clearOne    ; 1 long stays
        ; The last word. If the line is only in one word, D6 still has the first mask.
SEEKMASK_DrawLine.clearLast:
        OR.W      D3,D6
        AND.W     D6,(A4)
        BRA.W     DrawLineDone
        ; Invert: the same procedure with EOR. D6 = -1 after the first word.
SEEKMASK_DrawLine.invert:
        SUB.W     D1,D2
        BEQ.S     SEEKMASK_DrawLine.invertLast  ; only one word
        EOR.W     D6,(A4)+
        MOVEQ     #-1,D6
        SUBQ.W    #1,D2
        BEQ.S     SEEKMASK_DrawLine.invertLast  ; no full words
        LSR.W     #1,D2
        BCC.S     SEEKMASK_DrawLine.invertOne
        EOR.W     D6,(A4)+
        SUBQ.W    #1,D2
        BRA.S     SEEKMASK_DrawLine.invertMore
SEEKMASK_DrawLine.invertTwo:
        NOT.L     (A4)+
SEEKMASK_DrawLine.invertOne:
        NOT.L     (A4)+
        SUBQ.W    #2,D2
SEEKMASK_DrawLine.invertMore:
        BGT.S     SEEKMASK_DrawLine.invertTwo
        BEQ.S     SEEKMASK_DrawLine.invertOne
SEEKMASK_DrawLine.invertLast:
        AND.W     D3,D6
        EOR.W     D6,(A4)
        BRA.W     DrawLineDone
        ; Black: the same procedure with OR.
SEEKMASK_DrawLine.black:
        SUB.W     D1,D2
        BEQ.S     SEEKMASK_DrawLine.setLast     ; only one word
        OR.W      D6,(A4)+
        MOVEQ     #-1,D6
        SUBQ.W    #1,D2
        BEQ.S     SEEKMASK_DrawLine.setLast     ; no full words
        LSR.W     #1,D2
        BCC.S     SEEKMASK_DrawLine.setOne
        MOVE.W    D6,(A4)+
        SUBQ.W    #1,D2
        BRA.S     SEEKMASK_DrawLine.setMore
SEEKMASK_DrawLine.setTwo:
        MOVE.L    D6,(A4)+
SEEKMASK_DrawLine.setOne:
        MOVE.L    D6,(A4)+
        SUBQ.W    #2,D2
SEEKMASK_DrawLine.setMore:
        BGT.S     SEEKMASK_DrawLine.setTwo
        BEQ.S     SEEKMASK_DrawLine.setOne
SEEKMASK_DrawLine.setLast:
        AND.W     D3,D6
        OR.W      D6,(A4)
        BRA.W     DrawLineDone
        ; Vertical: one bit in one word of each row.
SEEKMASK_DrawLine.vertical:
        BSR.S     HVSETUP
        MOVE.W    maskTabBit(A0,D0.W),D0        ; D0 = the mask for the bit
        MOVE.W    bottom-dlMinRect(A6),D1
        SUB.W     top-dlMinRect(A6),D1
        SUBQ.W    #1,D1                         ; D1 = number of rows, minus 1 for DBF
        CMPI.W    #1,-dlMode(A6)
        BLT.S     SEEKMASK_DrawLine.blackDot    ; black
        BEQ.S     SEEKMASK_DrawLine.invertDot   ; invert
        NOT.W     D0
SEEKMASK_DrawLine.whiteDot:
        AND.W     D0,(A4)
        ADDA.W    D7,A4
        DBF       D1,SEEKMASK_DrawLine.whiteDot
        BRA.W     DrawLineDone
SEEKMASK_DrawLine.invertDot:
        EOR.W     D0,(A4)
        ADDA.W    D7,A4
        DBF       D1,SEEKMASK_DrawLine.invertDot
        BRA.W     DrawLineDone
SEEKMASK_DrawLine.blackDot:
        OR.W      D0,(A4)
        ADDA.W    D7,A4
        DBF       D1,SEEKMASK_DrawLine.blackDot
        BRA.W     DrawLineDone

;---------------------------------------------------------------------------------------------------
; HVSETUP                                                                                   $0144D4
;
; Finds the first pixel of a fast line in the bitmap, for FASTLINE.
;
; In:    A5.L  the port
;        A6    the frame of DrawLine
; Out:   A0.L  MASKTAB
;        A4.L  address of the word that has the pixel
;        D0.W  2 * the number of the bit in this word, an index in MASKTAB
;        D1.W  number of the word in the row
;        D7.W  bytes in a row
; Uses:  D0, D1, D7, A0, A4
; Name:  Apple, DrawLine.m.a:761
; Apple: QuickDraw/Classic/DrawLine.m.a:761-776
;---------------------------------------------------------------------------------------------------
HVSETUP:
        MOVEA.L   portBits+baseAddr(A5),A4
        MOVE.W    top-dlMinRect(A6),D0
        SUB.W     portBounds+top(A5),D0
        MOVE.W    portBits+rowBytes(A5),D7
        MULU.W    D7,D0
        ADDA.L    D0,A4
        MOVE.W    left-dlMinRect(A6),D0
        SUB.W     portBounds+left(A5),D0
        MOVE.W    D0,D1
        LSR.W     #4,D1                         ; 16 pixels for each word
        ADDA.W    D1,A4                         ; two times: the number is in words
        ADDA.W    D1,A4
        LEA       MASKTAB(PC),A0
        ANDI.W    #$F,D0
        ADD.W     D0,D0
        RTS

;---------------------------------------------------------------------------------------------------
; PutLine                                                                                   $014504
;
; Changes a line into inversion points and adds them to the points of an open region. An inversion
; point is a location where the region changes between inside and outside along a row. Only
; horizontal parts have such points. Thus a slanted line becomes a staircase, and a vertical line
; gives no points.
;
; There is a fault in the calculation of the space. It uses signed words, and no code here examines
; the limit. If the new size is more than 32767, the number is negative and the block does not
; become larger. The routine then writes the points after its end. If the number of bytes in use is
; more than 32767, it writes them before the block. One line with 4095 pixels or more
; in the 2 directions is sufficient. For a polygon, the sum of all its lines counts: 14 edges of 490
; by 340 pixels are sufficient.
;
; PROCEDURE PutLine(pt1, pt2: Point; buf: Handle; VAR index, bufMax: INTEGER)
;
; In:    20(SP).L  one end of the line
;        16(SP).L  the other end
;        12(SP).L  the handle of the points
;        8(SP).L  address of a word: the number of bytes in use
;        4(SP).L  address of a word: the size of the block
; Out:   the points in the block, and the 2 words
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/PutLine.m.a:45-236
;---------------------------------------------------------------------------------------------------
PutLine:
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVE.W    plPt1+h(SP),D2
        MOVE.W    plPt2+h(SP),D4
        CMP.W     D2,D4
        BEQ.W     PutLine.exit                  ; vertical: no points
        ; Each step of the staircase has 2 points, 8 bytes. The number of steps is not more than the
        ; smaller distance + 1.
        MOVE.W    D2,D0
        SUB.W     D4,D0
        BPL.S     PutLine.widthKnown
        NEG.W     D0
PutLine.widthKnown:
        MOVE.W    plPt1+v(SP),D1
        SUB.W     plPt2+v(SP),D1
        BPL.S     PutLine.heightKnown
        NEG.W     D1
PutLine.heightKnown:
        CMP.W     D1,D0
        BLE.S     PutLine.smaller
        MOVE.W    D1,D0
PutLine.smaller:
        ADDQ.W    #1,D0
        LSL.W     #3,D0                         ; D0 = number of bytes for the line
        MOVEA.L   plBuf(SP),A3
        MOVEA.L   plIndex(SP),A4
        ADD.W     (A4),D0                       ; D0 = the new number of bytes in use
        MOVEA.L   plBufMax(SP),A0
        CMP.W     (A0),D0                       ; is the block large enough?
        BLE.S     PutLine.sizeGood
        ADDI.W    #$200,D0                      ; no: add 512 bytes more than necessary
        MOVE.W    D0,(A0)
        MOVE.L    A3,-(SP)
        MOVE.W    D0,-(SP)
        JSR       SetHSize(PC)
        MOVE.W    plPt1+h(SP),D2                ; load D2 again after the call
PutLine.sizeGood:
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
        BRA.S     PutLine.saveIndex
PutLine.slanted:
        BGT.S     PutLine.sorted                ; pt1 is at the top
        EXG       D1,D3
        EXG       D2,D4
PutLine.sorted:
        MOVE.W    D1,D6                         ; D6 = the row
        ; D7 = slope, the horizontal change for each row, a Fixed number.
        CLR.L     -(SP)                         ; space for the result
        MOVE.W    D4,-(SP)
        SUB.W     D2,(SP)
        MOVE.W    D3,-(SP)
        SUB.W     D1,(SP)
        _FixRatio
        MOVE.L    (SP)+,D7
        ; D1 = the horizontal coordinate, a Fixed number. It starts at the top end + 1/2 + slope/2,
        ; the center of the row.
        MOVE.W    D2,D1
        SWAP      D1
        MOVE.W    #-$8000,D1
        MOVE.L    D7,D0
        ASR.L     #1,D0
        ADD.L     D0,D1
        ; Adjust the start for the slope: + slope if the slope is from 0 to 1, + 1 if it is less
        ; than -1. DrawLine adjusts its left edge with the same values. If the slope is not
        ; negative, it also subtracts pen height * slope. Thus the outline has the left edge of a line
        ; that has a pen of height 0. No source tells why an outline has this edge.
        MOVE.L    #$10000,D0                    ; 1.0
        TST.L     D7
        BMI.S     PutLine.toLeft                ; the line goes to the left
        CMP.L     D0,D7
        BGE.S     PutLine.adjusted
        ADD.L     D7,D1
        BRA.S     PutLine.adjusted
PutLine.toLeft:
        CMPI.L    #-$10000,D7                   ; -1.0
        BGE.S     PutLine.adjusted
        ADD.L     D0,D1
PutLine.adjusted:
        MOVE.W    D2,D5                         ; D5 = the coordinate at the last point
        ; For each row: if the integer part changed, add the 2 ends of a horizontal step.
PutLine.nextRow:
        SWAP      D1
        CMP.W     D1,D5
        BEQ.S     PutLine.noStep                ; no step in this row
        MOVE.W    D6,(A3)+                      ; from the last coordinate
        MOVE.W    D5,(A3)+
        MOVE.W    D1,D5
        MOVE.W    D6,(A3)+                      ; to the new one
        MOVE.W    D5,(A3)+
PutLine.noStep:
        SWAP      D1
        ADDQ.W    #1,D6
        ADD.L     D7,D1
        CMP.W     D6,D3                         ; at the bottom?
        BNE.S     PutLine.nextRow
        ; The last step goes to the accurate end of the line. Thus lines that touch at an end make a
        ; closed outline.
        CMP.W     D4,D5
        BEQ.S     PutLine.saveIndex
        MOVE.W    D6,(A3)+
        MOVE.W    D5,(A3)+
        MOVE.W    D6,(A3)+
        MOVE.W    D4,(A3)+
PutLine.saveIndex:
        MOVEA.L   plBuf(SP),A0
        SUBA.L    (A0),A3
        MOVE.W    A3,(A4)                       ; the new number of bytes in use
PutLine.exit:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        MOVEA.L   (SP)+,A0
        ADDA.W    #20,SP                        ; remove the arguments
        JMP       (A0)
