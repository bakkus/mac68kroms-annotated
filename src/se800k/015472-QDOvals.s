; 015472-QDOvals.s
; QuickDraw: round rectangles, ovals, arcs and angles (RRects.a, Ovals.a, Arcs.a, Angles.a)
; $015472-$0160F2
;
; This module draws all shapes that have curves, and calculates with angles. Programs call it
; through traps such as PaintOval. Each of these calls sets a verb and goes to the grafProcs of the
; port. The standard routines are StdOval and StdArc here, and StdRRect in 0149F4-QDBitBlt.s.
;
; ONE ROUTINE FOR ALL SHAPES. The 3 standard routines call DrawArc. An oval is a round rectangle
; with corners as large as the rectangle. An oval or a round rectangle is also an arc of 360
; degrees. An argument tells DrawArc to draw only an outline, as thick as the pen. If a region is
; open, the verb frame also adds the outline to it (PutOval). The introduction of 0160F2-QDRegions.s
; tells what the points are that PutOval writes. An arc does not go into a region.
;
; THE EDGE OF AN OVAL. InitOval prepares a state record for the top row. BumpOval then gives the
; left and right edges of one row after the other, without a multiplication. The rule for a row is
;
;     x * x * (height / width)^2 = r * r - y * y
;
; Here x and y are the distances from the center. The unit is 1/2 pixel, thus r is the height.
; BumpOval moves the 2 edges by 1/2 pixel until the left part of the rule fits the right part. The
; squares 0, 1, 4 and 9 have the differences 1, 3 and 5. Thus it only adds or subtracts the next
; difference. The squares and differences in the record have the factor (height / width)^2.
;
; The record of an oval:
;
;     $00  OVALTOP         the first row
;     $02  OVALBOT         the row after the last one
;     $04  OVALY           y
;     $06  RSQYSQ          r * r - y * y, a long
;     $0A  SQUARE          x * x * (height / width)^2, 64 bits with 32 for the fraction
;     $12  ODDNUM          the next difference, 64 bits
;     $1A  ODDBUMP         the change of ODDNUM for each step, 64 bits
;     $22  LEFTMOSTEDGE    the left edge, Fixed
;     $26  RIGHTMOSTEDGE   the right edge, Fixed
;     $2A  ONEHALF         1/2, Fixed
;
; Each row starts from the row before it. Thus the callers start at the top of the oval, also if
; they do not draw there. On the straight sides of a round rectangle they do not call BumpOval.
;
; HOW DRAWARC WORKS.
;
;     1. It stops if no part of the rectangle is in the bounds of the bitmap, clipRgn and visRgn. It
;        uses fast loops without a mask if the pattern is black or white, clipRgn is a rectangle,
;        and the necessary part of visRgn is a rectangle.
;     2. For an arc, it finds line1 and line2, which go from the center to the ends of the arc. It
;        calculates their slopes, and where they cross the top of the rectangle.
;     3. It prepares the record of the oval. For an outline, it prepares a second one for the hole.
;     4. For each row, it moves the edges and gets the mask of the clip regions (SeekRgn). Then it
;        draws the parts of the row with DrawSlab. A row has 3 parts at most.
;
; At the center, an arc goes from the top part into the bottom part. There, line1 and line2 change
; their functions.
;
; ANGLES. 0 degrees is up, and a positive arc goes clockwise. The angles are relative to the
; rectangle: 45 degrees is always the direction of its top right corner. A slope is the horizontal
; movement for each row down, thus -tan(angle). SlopeFromAngle has a table for equal sides, and
; DrawArc multiplies the slope by width / height. AngleFromSlope has no table. It tries 0, 1, 2
; degrees and more with the code of SlopeFromAngle. PtToAngle gives an angle that PaintArc can use.
;
; WHERE TO START. Read StdOval, InitOval and BumpOval, and then DrawArc. The loop of DrawArc for the
; rows starts at NEXTROW_DrawArc. SARC_DrawArc and HOVAL_DrawArc are parts of this loop.
;
; FAULTS. PutOval, DrawArc, BumpOval and PtToAngle have faults.

;---------------------------------------------------------------------------------------------------
; FrameRoundRect                                                                            $015472
;
; Draws the outline of a round rectangle with the pen. Trap $A8B0.
;
; In:    4(SP).W  height of the corner ovals
;        6(SP).W  width of the corner ovals
;        8(SP).L  address of the rectangle
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: RRects.a:91-100
;---------------------------------------------------------------------------------------------------
FrameRoundRect:
        MOVEQ     #frame,D0
        BRA.S     CallRRect

;---------------------------------------------------------------------------------------------------
; PaintRoundRect                                                                            $015476
;
; Fills a round rectangle with the pattern and the mode of the pen. Trap $A8B1.
;
; In:    the same as FrameRoundRect
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: RRects.a:107-109
;---------------------------------------------------------------------------------------------------
PaintRoundRect:
        MOVEQ     #paint,D0
        BRA.S     CallRRect

;---------------------------------------------------------------------------------------------------
; EraseRoundRect                                                                            $01547A
;
; Fills a round rectangle with the background pattern. Trap $A8B2.
;
; In:    the same as FrameRoundRect
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: RRects.a:116-118
;---------------------------------------------------------------------------------------------------
EraseRoundRect:
        MOVEQ     #erase,D0
        BRA.S     CallRRect

;---------------------------------------------------------------------------------------------------
; InvertRoundRect                                                                           $01547E
;
; Inverts all pixels in a round rectangle. Trap $A8B3.
;
; In:    the same as FrameRoundRect
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: RRects.a:125-127
;---------------------------------------------------------------------------------------------------
InvertRoundRect:
        MOVEQ     #invert,D0
        BRA.S     CallRRect

;---------------------------------------------------------------------------------------------------
; FillRoundRect                                                                             $015482
;
; Fills a round rectangle with a pattern that the caller gives. Trap $A8B4. The pattern goes into
; the port, because the standard routines have no parameter for it. Then the code goes on into
; CallRRect.
;
; In:    4(SP).L  address of the pattern
;        8(SP).W  height of the corner ovals
;        $A(SP).W width of the corner ovals
;        $C(SP).L address of the rectangle
; Out:   fillPat of the port
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: RRects.a:134-144
;---------------------------------------------------------------------------------------------------
FillRoundRect:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEA.L   (SP)+,A1                      ; the pattern
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; thePort
        LEA       fillPat(A0),A0
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (A1)+,(A0)+
        MOVEQ     #fill,D0
        ; Apple's source has a short branch to CallRRect here. The 68000 has no short branch to the
        ; next instruction. The ROM has a NOP.
        NOP

;---------------------------------------------------------------------------------------------------
; CallRRect                                                                                 $015498
;
; Calls the round rectangle routine of the current port. It puts the verb below the other
; parameters, which makes the stack correct for rRectProc(verb, r, ovalWidth, ovalHeight), and
; jumps. A port without grafProcs gets the standard routine. Its address comes from the trap table,
; thus a program that replaces the trap StdRRect changes all round rectangles.
;
; In:    D0.B     the verb
;        the stack of FrameRoundRect
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Name:  Apple, RRects.m.a:168
; Apple: QuickDraw/Classic/RRects.m.a:168-183
;---------------------------------------------------------------------------------------------------
CallRRect:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVE.L    (SP)+,D1                      ; the 2 oval sizes
        MOVEA.L   (SP)+,A1                      ; the rectangle
        MOVE.B    D0,-(SP)
        MOVE.L    A1,-(SP)
        MOVE.L    D1,-(SP)
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; thePort
        MOVE.L    grafProcs(A0),D0              ; for the BEQ: a MOVEA does not change the condition codes
        MOVEA.L   JStdRRect,A0                  ; StdRRect in the trap table
        BEQ.S     CallRRect.jump                ; grafProcs = NIL: the standard routine
        MOVEA.L   D0,A0
        MOVEA.L   rRectProc(A0),A0
CallRRect.jump:
        JMP       (A0)                          ; it returns to the caller of the trap

;---------------------------------------------------------------------------------------------------
; StdOval                                                                                   $0154BC
;
; The standard routine for ovals, for all 5 verbs. CallOval uses it if the port has no grafProcs. It
; records the oval in an open picture, adds it to an open region (only to frame), and draws it. An
; oval is a round rectangle with corners as large as the rectangle.
;
; In:    4(SP).L  address of the rectangle
;        8(SP).B  verb: 0 frame, 1 paint, 2 erase, 3 invert, 4 fill
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Ovals.a:15-80
;---------------------------------------------------------------------------------------------------
StdOval:
        LINK.W    A6,#-4                        ; 2 words: the oval width at -2(A6), the height at -4(A6)
        MOVEM.L   D7/A3-A4,-(SP)
        MOVE.B    sovVerb(A6),D7
        JSR       CheckPic(PC)                  ; A3 = port, A4 = QuickDraw globals
        BLE.S     StdOval.draw                  ; no open picture, or a program hid the pen one more time
        MOVE.B    D7,-(SP)
        JSR       PutPicVerb(PC)                ; pen and patterns that the verb uses, if they changed
        MOVEQ     #$50,D0                       ; opcodes $50-$54: oval, plus the verb
        ADD.W     D7,D0
        MOVE.B    D0,-(SP)
        MOVE.L    sovRect(A6),-(SP)
        JSR       PutPicRect(PC)
StdOval.draw:
        MOVEA.L   sovRect(A6),A0
        MOVE.W    right(A0),D0
        SUB.W     left(A0),D0
        MOVE.W    D0,h-sovSize(A6)              ; oval width = width of the rectangle
        MOVE.W    bottom(A0),D0
        SUB.W     (A0),D0
        MOVE.W    D0,-sovSize(A6)               ; oval height = height of the rectangle
        MOVE.L    A0,-(SP)                      ; for DrawArc: the rectangle
        TST.B     D7                            ; frame = 0
        BNE.S     StdOval.solid                 ; not frame: solid
        TST.L     rgnSave(A3)
        BEQ.S     StdOval.hollow                ; no open region
        ; Frame with an open region: add the outline to the region.
        MOVE.L    A0,-(SP)
        MOVE.L    -sovSize(A6),-(SP)            ; width and height together
        MOVE.L    rgnBuf(A4),-(SP)
        PEA       rgnIndex(A4)
        PEA       rgnMax(A4)
        JSR       PutOval(PC)
StdOval.hollow:
        MOVE.B    #1,-(SP)                      ; hollow = true
        BRA.S     StdOval.args
StdOval.solid:
        CLR.B     -(SP)                         ; hollow = false
StdOval.args:
        MOVE.L    -sovSize(A6),-(SP)
        JSR       PushVerb(PC)                  ; mode and pattern for the verb in D7
        CLR.W     -(SP)                         ; startAngle = 0
        MOVE.W    #360,-(SP)                    ; arcAngle = 360: complete
        JSR       DrawArc(PC)
        MOVEM.L   (SP)+,D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; FrameOval                                                                                 $015544
;
; Draws the outline of an oval with the pen. Trap $A8B7.
;
; In:    4(SP).L  address of the rectangle around the oval
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Ovals.a:84-92
;---------------------------------------------------------------------------------------------------
FrameOval:
        MOVEQ     #frame,D0
        BRA.S     CallOval

;---------------------------------------------------------------------------------------------------
; PaintOval                                                                                 $015548
;
; Fills an oval with the pattern and the mode of the pen. Trap $A8B8.
;
; In:    the same as FrameOval
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Ovals.a:99-101
;---------------------------------------------------------------------------------------------------
PaintOval:
        MOVEQ     #paint,D0
        BRA.S     CallOval

;---------------------------------------------------------------------------------------------------
; EraseOval                                                                                 $01554C
;
; Fills an oval with the background pattern. Trap $A8B9.
;
; In:    the same as FrameOval
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Ovals.a:108-110
;---------------------------------------------------------------------------------------------------
EraseOval:
        MOVEQ     #erase,D0
        BRA.S     CallOval

;---------------------------------------------------------------------------------------------------
; InvertOval                                                                                $015550
;
; Inverts all pixels in an oval. Trap $A8BA.
;
; In:    the same as FrameOval
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Ovals.a:117-119
;---------------------------------------------------------------------------------------------------
InvertOval:
        MOVEQ     #invert,D0
        BRA.S     CallOval

;---------------------------------------------------------------------------------------------------
; FillOval                                                                                  $015554
;
; Fills an oval with a pattern that the caller gives. Trap $A8BB. The pattern goes into the port, as
; in FillRoundRect. Then the code goes on into CallOval.
;
; In:    4(SP).L  address of the pattern
;        8(SP).L  address of the rectangle around the oval
; Out:   fillPat of the port
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Ovals.a:126-136
;---------------------------------------------------------------------------------------------------
FillOval:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEA.L   (SP)+,A1                      ; the pattern
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; thePort
        LEA       fillPat(A0),A0
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (A1)+,(A0)+
        MOVEQ     #fill,D0
        NOP                                     ; a branch to CallOval in Apple's source, as in FillRoundRect

;---------------------------------------------------------------------------------------------------
; CallOval                                                                                  $01556A
;
; Calls the oval routine of the current port, in the same way as CallRRect: ovalProc(verb, r), or
; StdOval from the trap table.
;
; In:    D0.B     the verb
;        the stack of FrameOval
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Name:  Apple, Ovals.m.a:159
; Apple: QuickDraw/Classic/Ovals.m.a:159-172
;---------------------------------------------------------------------------------------------------
CallOval:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEA.L   (SP)+,A1                      ; the rectangle
        MOVE.B    D0,-(SP)
        MOVE.L    A1,-(SP)
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; thePort
        MOVE.L    grafProcs(A0),D0              ; for the BEQ: a MOVEA does not change the condition codes
        MOVEA.L   JStdOval,A0                   ; StdOval in the trap table
        BEQ.S     CallOval.jump                 ; grafProcs = NIL: the standard routine
        MOVEA.L   D0,A0
        MOVEA.L   ovalProc(A0),A0
CallOval.jump:
        JMP       (A0)                          ; it returns to the caller of the trap

;---------------------------------------------------------------------------------------------------
; PutOval                                                                                   $01558A
;
; Adds the outline of a round rectangle to the open region, as inversion points. An inversion point
; is a corner of the outline on the grid of pixels. The routine goes down the oval row by row, as
; DrawArc does. Where the left or the right edge moves, it adds 2 points: the new position and the
; last one. CloseRgn makes a region from all points in the buffer.
;
; ADDA.W extends the sign of rgnIndex and rgnMax. If rgnMax is 32768 or more, A1 is before the start
; of the block. Then each call of PUTPT adds 1024 to the size. After at most 32 calls, the size word
; becomes small again, and SetHSize makes the block small. If rgnIndex is 32768 or more, the points
; go before the block. Thus the points can go out of the block, as in PutRect.
;
; In:    4(SP).L   address of the size of the buffer (rgnMax), a word
;        8(SP).L   address of the offset of the next point (rgnIndex), a word
;        $C(SP).L  handle of the buffer
;        $10(SP).W height of the corner ovals
;        $12(SP).W width of the corner ovals
;        $14(SP).L address of the rectangle
; Out:   points in the buffer, the index and the size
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
        JSR       PUTPT(PC)
        MOVE.W    -poOldRight(A6),D5
        JSR       PUTPT(PC)
PutOval.row:
        CMP.W     -poSkipTop(A6),D6
        BLT.S     PutOval.curve                 ; in the top corners
        CMP.W     -poSkipBot(A6),D6
        BLT.S     PutOval.next                  ; straight sides: no change
PutOval.curve:
        MOVEM.L   D6/A1-A3,-(SP)
        LEA       -poOval(A6),A3
        MOVE.W    D6,D0
        JSR       BumpOval(PC)                  ; calculate the edges of this row
        MOVEM.L   (SP)+,D6/A1-A3
        MOVE.W    -poOval+LEFTMOSTEDGE(A6),D5
        CMP.W     -poOldLeft(A6),D5
        BEQ.S     PutOval.right                 ; the left edge did not move
        JSR       PUTPT(PC)                     ; the new left edge
        MOVE.W    -poOldLeft(A6),D5             ; and the last one, on the same row
        JSR       PUTPT(PC)
        MOVE.W    -poOval+LEFTMOSTEDGE(A6),-poOldLeft(A6)
PutOval.right:
        MOVE.W    -poOval+RIGHTMOSTEDGE(A6),D5
        CMP.W     -poOldRight(A6),D5
        BEQ.S     PutOval.next                  ; the right edge did not move
        JSR       PUTPT(PC)
        MOVE.W    -poOldRight(A6),D5
        JSR       PUTPT(PC)
        MOVE.W    -poOval+RIGHTMOSTEDGE(A6),-poOldRight(A6)
PutOval.next:
        ADDQ.W    #1,D6
        CMP.W     -poOval+OVALBOT(A6),D6
        BLT.S     PutOval.row
        ; The bottom edge: a point at each end.
        MOVE.W    -poOldLeft(A6),D5
        JSR       PUTPT(PC)
        MOVE.W    -poOldRight(A6),D5
        JSR       PUTPT(PC)
        SUBA.L    A2,A3
        MOVEA.L   poIndex(A6),A0
        MOVE.W    A3,(A0)                       ; the new index
        MOVEM.L   (SP)+,D0-D7/A1-A5
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #poParams,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; PUTPT                                                                                     $015680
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
; Out:   A1-A3 the new values
; Uses:  A1-A3
; Name:  Apple, PutOval.m.a:233
; Apple: QuickDraw/Classic/PutOval.m.a:233-276
;---------------------------------------------------------------------------------------------------
PUTPT:
        CMPA.L    A1,A3
        BLT.S     PUTPT.space                   ; there is space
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
PUTPT.space:
        CMPA.L    A2,A3
        BEQ.S     PUTPT.add                     ; the buffer is empty: there is no last point
        CMP.W     h-4(A3),D5                    ; the same horizontal coordinate?
        BNE.S     PUTPT.add
        CMP.W     v-4(A3),D6                    ; the same vertical coordinate?
        BNE.S     PUTPT.add
        SUBQ.W    #4,A3                         ; the points are the same: remove the last point
        RTS
PUTPT.add:
        MOVE.W    D6,(A3)+                      ; a point is v, then h
        MOVE.W    D5,(A3)+
        RTS

;---------------------------------------------------------------------------------------------------
; StdArc                                                                                    $0156C8
;
; The standard routine for arcs and wedges, for all 5 verbs. CallArc uses it if the port has no
; grafProcs. It records the arc in an open picture and draws it. A frame is only the curve, the
; other verbs draw the full wedge. This routine does not look for an open region, thus arcs do not
; become part of a region.
;
; In:    4(SP).W  arcAngle in degrees, positive = clockwise
;        6(SP).W  startAngle in degrees, 0 = up
;        8(SP).L  address of the rectangle around the full oval
;        $C(SP).B verb: 0 frame, 1 paint, 2 erase, 3 invert, 4 fill
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Arcs.a:17-81
;---------------------------------------------------------------------------------------------------
StdArc:
        LINK.W    A6,#-4                        ; 2 words: the oval width at -2(A6), the height at -4(A6)
        MOVEM.L   D4/D7/A3-A4,-(SP)             ; StdArc does not use D4
        MOVE.B    sacVerb(A6),D7
        JSR       CheckPic(PC)                  ; A3 = port, A4 = QuickDraw globals
        BLE.S     StdArc.draw                   ; no open picture, or a program hid the pen one more time
        MOVE.B    D7,-(SP)
        JSR       PutPicVerb(PC)                ; pen and patterns that the verb uses, if they changed
        MOVEQ     #$60,D0                       ; opcodes $60-$64: arc, plus the verb
        ADD.W     D7,D0
        MOVE.B    D0,-(SP)
        MOVE.L    sacRect(A6),-(SP)
        JSR       PutPicRect(PC)
        MOVE.W    sacStart(A6),-(SP)            ; startAngle
        JSR       PutPicWord(PC)
        MOVE.W    sacArc(A6),-(SP)              ; arcAngle
        JSR       PutPicWord(PC)
StdArc.draw:
        MOVEA.L   sacRect(A6),A0
        MOVE.W    right(A0),D0
        SUB.W     left(A0),D0
        MOVE.W    D0,h-sacSize(A6)              ; oval width = width of the rectangle
        MOVE.W    bottom(A0),D0
        SUB.W     (A0),D0
        MOVE.W    D0,-sacSize(A6)               ; oval height = height of the rectangle
        MOVE.L    A0,-(SP)                      ; for DrawArc: the rectangle
        CLR.B     -(SP)                         ; hollow = false
        TST.B     D7
        BNE.S     StdArc.args                   ; not frame: the full wedge
        MOVE.B    #1,(SP)                       ; hollow = true
StdArc.args:
        MOVE.L    -sacSize(A6),-(SP)            ; width and height together
        JSR       PushVerb(PC)                  ; mode and pattern for the verb in D7
        MOVE.W    sacStart(A6),-(SP)            ; startAngle
        MOVE.W    sacArc(A6),-(SP)              ; arcAngle
        JSR       DrawArc(PC)
        MOVEM.L   (SP)+,D4/D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$A,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; FrameArc                                                                                  $015746
;
; Draws a part of the outline of an oval with the pen. Trap $A8BE.
;
; In:    4(SP).W  arcAngle in degrees, positive = clockwise
;        6(SP).W  startAngle in degrees, 0 = up
;        8(SP).L  address of the rectangle around the full oval
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Arcs.a:85-93
;---------------------------------------------------------------------------------------------------
FrameArc:
        MOVEQ     #frame,D0
        BRA.S     CallArc

;---------------------------------------------------------------------------------------------------
; PaintArc                                                                                  $01574A
;
; Fills a wedge of an oval with the pattern and the mode of the pen. Trap $A8BF.
;
; In:    the same as FrameArc
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Arcs.a:100-102
;---------------------------------------------------------------------------------------------------
PaintArc:
        MOVEQ     #paint,D0
        BRA.S     CallArc

;---------------------------------------------------------------------------------------------------
; EraseArc                                                                                  $01574E
;
; Fills a wedge of an oval with the background pattern. Trap $A8C0.
;
; In:    the same as FrameArc
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Arcs.a:109-111
;---------------------------------------------------------------------------------------------------
EraseArc:
        MOVEQ     #erase,D0
        BRA.S     CallArc

;---------------------------------------------------------------------------------------------------
; InvertArc                                                                                 $015752
;
; Inverts all pixels in a wedge of an oval. Trap $A8C1.
;
; In:    the same as FrameArc
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Arcs.a:118-120
;---------------------------------------------------------------------------------------------------
InvertArc:
        MOVEQ     #invert,D0
        BRA.S     CallArc

;---------------------------------------------------------------------------------------------------
; FillArc                                                                                   $015756
;
; Fills a wedge of an oval with a pattern that the caller gives. Trap $A8C2. The pattern goes into
; the port, as in FillRoundRect. Then the code goes on into CallArc.
;
; In:    4(SP).L  address of the pattern
;        8(SP).W  arcAngle
;        $A(SP).W startAngle
;        $C(SP).L address of the rectangle around the full oval
; Out:   fillPat of the port
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Arcs.a:127-136
;---------------------------------------------------------------------------------------------------
FillArc:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEA.L   (SP)+,A1                      ; the pattern
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; thePort
        LEA       fillPat(A0),A0
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (A1)+,(A0)+
        MOVEQ     #fill,D0
        NOP                                     ; a branch to CallArc in Apple's source, as in FillRoundRect

;---------------------------------------------------------------------------------------------------
; CallArc                                                                                   $01576C
;
; Calls the arc routine of the current port, in the same way as CallRRect: arcProc(verb, r,
; startAngle, arcAngle), or StdArc from the trap table.
;
; In:    D0.B     the verb
;        the stack of FrameArc
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Name:  Apple, Arcs.m.a:157
; Apple: QuickDraw/Classic/Arcs.m.a:157-171
;---------------------------------------------------------------------------------------------------
CallArc:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVE.L    (SP)+,D1                      ; the 2 angles
        MOVEA.L   (SP)+,A1                      ; the rectangle
        MOVE.B    D0,-(SP)
        MOVE.L    A1,-(SP)
        MOVE.L    D1,-(SP)
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; thePort
        MOVE.L    grafProcs(A0),D0              ; for the BEQ: a MOVEA does not change the condition codes
        MOVEA.L   JStdArc,A0                    ; StdArc in the trap table
        BEQ.S     CallArc.jump                  ; grafProcs = NIL: the standard routine
        MOVEA.L   D0,A0
        MOVEA.L   arcProc(A0),A0
CallArc.jump:
        JMP       (A0)                          ; it returns to the caller of the trap

;---------------------------------------------------------------------------------------------------
; DrawArc                                                                                   $015790
;
; Draws all shapes of QuickDraw that have curves: ovals, round rectangles, arcs and wedges, full or
; as an outline. It goes down row by row. An oval state record gives the left and the right edge of
; the outer oval on each row. A different record gives the hole of an outline. For an arc, line1 and
; line2 go from the center to the ends of the arc and cut the row. DrawSlab draws the parts that
; stay, through the mask. This part prepares all values. The loop starts in INITONE_DrawArc.
;
; There is a fault: the center is (top + bottom) / 2 in signed words. If the sum is more than 32767,
; the lines of an arc start at an incorrect point. The same occurs for left + right. A system patch
; corrects this (AllB&WQDPatch.a:349-449).
;
; In:    4(SP).W   arcAngle in degrees, negative = counterclockwise
;        6(SP).W   startAngle in degrees, 0 = up
;        8(SP).L   address of the pattern
;        $C(SP).W  transfer mode, 8 to 15. With other modes the routine does not draw
;        $E(SP).W  height of the corner ovals
;        $10(SP).W width of the corner ovals
;        $12(SP).B not zero: only an outline, as thick as the pen
;        $14(SP).L address of the rectangle
;        A5.L      address of the pointer to the QuickDraw globals
; Out:   none
; Uses:  A0
; Name:  Apple, DrawArc.m.a:46
; Apple: QuickDraw/Classic/DrawArc.m.a:46-534
;---------------------------------------------------------------------------------------------------
DrawArc:
        LINK.W    A6,#-daPatIndex               ; daPatIndex is the last field, thus this is the size of the frame
        MOVEM.L   D0-D7/A1-A5,-(SP)
        MOVE.L    SP,-daSaveStk(A6)
        MOVE.L    A5,-daSaveA5(A6)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A3                       ; thePort
        TST.W     pnVis(A3)
        BLT.W     GOHOME_DrawArc                ; the pen is hidden
        MOVE.L    A3,-daPort(A6)
        MOVEQ     #-8,D0
        AND.W     daMode(A6),D0
        CMPI.W    #patCopy,D0                   ; only pattern modes, 8 to 15
        BNE.W     GOHOME_DrawArc
        ; A negative colrBit stops the color separation. Then ColorMap does not change the mode or
        ; the pattern, and the call is not necessary.
        TST.W     colrBit(A3)
        BMI.S     DrawArc.port
        MOVE.W    daMode(A6),-(SP)
        MOVE.L    daPat(A6),-(SP)
        JSR       ColorMap(PC)
        MOVE.L    (SP)+,daPat(A6)               ; ColorMap changes its parameters on the stack
        MOVE.W    (SP)+,daMode(A6)
        ; From here to the end, A5 is the port and not the globals. A2 = clipRgn, A3 = visRgn.
DrawArc.port:
        MOVEA.L   A3,A5
        MOVEA.L   clipRgn(A5),A2
        MOVEA.L   (A2),A2
        MOVEA.L   visRgn(A5),A3
        MOVEA.L   (A3),A3
        MOVE.L    daDstRect(A6),-(SP)
        PEA       portBounds(A5)
        PEA       rgnBBox(A2)
        PEA       rgnBBox(A3)
        MOVE.W    #4,-(SP)                      ; 4 rectangles
        PEA       -daMinRect(A6)
        JSR       RSect(PC)                     ; their intersection
        BEQ.W     GOHOME_DrawArc                ; no pixel to draw
        ; Is the fast procedure possible? It uses no mask and no pattern. The conditions: only a
        ; rectangle clips, and the pattern is black or white.
        CLR.B     -daFastFlag(A6)
        CMPI.W    #rgnData,(A2)                 ; a region of 10 bytes is a rectangle
        BNE.S     DrawArc.angles                ; clipRgn is not
        CMPI.W    #rgnData,(A3)
        BEQ.S     DrawArc.pattern               ; the 2 regions are rectangles
        MOVE.L    visRgn(A5),-(SP)
        PEA       -daMinRect(A6)
        JSR       TrimRect(PC)                  ; is the part of visRgn in daMinRect a rectangle?
        BLT.W     GOHOME_DrawArc                ; that part is empty
        BGT.S     DrawArc.angles                ; no rectangle
DrawArc.pattern:
        MOVEA.L   daPat(A6),A0
        MOVE.L    (A0)+,D0
        CMP.L     (A0)+,D0                      ; are the 2 long words the same?
        BNE.S     DrawArc.angles
        NOT.L     D0
        BEQ.S     DrawArc.solid                 ; all ones: black
        NOT.L     D0
        BNE.S     DrawArc.angles                ; not all zeros: not white
        EORI.W    #4,daMode(A6)                 ; to draw white is to draw black in the inverse mode
DrawArc.solid:
        ST        -daFastFlag(A6)
        MOVEQ     #7,D0
        AND.W     daMode(A6),D0
        MOVE.B    DrawArc.map(PC,D0.W),D0
        BMI.W     GOHOME_DrawArc                ; this mode does not change a pixel
        MOVE.W    D0,daMode(A6)                 ; this gives 0, 1 or 2
        BRA.S     DrawArc.angles
DrawArc.map:
        DC.B      0                             ; patCopy with black: black
        DC.B      0                             ; patOr with black: black
        DC.B      1                             ; patXor with black: invert
        DC.B      2                             ; patBic with black: white
        DC.B      2                             ; notPatCopy with black: white
        DC.B      $FF,$FF,$FF                   ; notPatOr, notPatXor, notPatBic with black: no change
        ; Make the angles correct: arcAngle positive, startAngle from 0 to 359.
DrawArc.angles:
        CLR.B     -daSkipFlag(A6)
        MOVE.W    daArcAngle(A6),D0
        BEQ.W     GOHOME_DrawArc                ; an arc of 0 degrees
        BPL.S     DrawArc.positive
        ADD.W     D0,daStart(A6)                ; negative: start at the other end
        NEG.W     D0
        MOVE.W    D0,daArcAngle(A6)
DrawArc.positive:
        CMPI.W    #360,D0
        SLT       -daArcFlag(A6)
        BGE.W     DrawArc.ovals                 ; a full oval: line1 and line2 are not necessary
        MOVE.W    daStart(A6),D0
        EXT.L     D0
        DIVS.W    #360,D0
        SWAP      D0                            ; the remainder
        TST.W     D0
        BPL.S     DrawArc.start
        ADDI.W    #360,D0
DrawArc.start:
        MOVE.W    D0,daStart(A6)
        ADD.W     daArcAngle(A6),D0
        CMPI.W    #360,D0
        BLT.S     DrawArc.stop
        SUBI.W    #360,D0
DrawArc.stop:
        MOVE.W    D0,-daStopAngle(A6)
        ; Find the center and the size of the rectangle.
        MOVEA.L   daDstRect(A6),A0
        MOVE.W    (A0),D0
        ADD.W     bottom(A0),D0
        ASR.W     #1,D0
        MOVE.W    D0,-daMidV(A6)
        MOVE.W    left(A0),D0
        ADD.W     right(A0),D0
        ASR.W     #1,D0
        MOVE.W    D0,-daMidH(A6)
        MOVE.W    right(A0),D0
        SUB.W     left(A0),D0
        MOVE.W    D0,-daWidth(A6)
        MOVE.W    bottom(A0),D0
        SUB.W     (A0),D0
        MOVE.W    D0,-daHeight(A6)
        CLR.L     -(SP)
        MOVE.W    -daWidth(A6),-(SP)
        MOVE.W    -daHeight(A6),-(SP)
        _FixRatio
        MOVE.L    (SP)+,D7                      ; width / height
        ; The slope is the horizontal movement of line1 or line2 for each row. QuickDraw adjusts the
        ; angles to the rectangle: 45 degrees is always the corner. SlopeFromAngle gives the slope
        ; for equal sides. Thus the routine multiplies it by width / height.
        CLR.L     -(SP)
        MOVE.W    daStart(A6),-(SP)
        JSR       SlopeFromAngle(PC)            ; slope = -tan(angle)
        MOVE.L    (SP)+,D0
        CLR.L     -(SP)
        MOVE.L    D0,-(SP)
        MOVE.L    D7,-(SP)
        _FixMul
        MOVE.L    (SP)+,-daSlope1(A6)
        CLR.L     -(SP)
        MOVE.W    -daStopAngle(A6),-(SP)
        JSR       SlopeFromAngle(PC)
        MOVE.L    (SP)+,D0
        CLR.L     -(SP)
        MOVE.L    D0,-(SP)
        MOVE.L    D7,-(SP)
        _FixMul
        MOVE.L    (SP)+,-daSlope2(A6)
        ; Find where line1 and line2 cross the top of the rectangle: center - slope * height / 2. For
        ; example, a rectangle is 100 pixels wide and 50 high, and the angle is 45 degrees. The slope
        ; is -1 * 100 / 50 = -2. The top is 25 rows above the center. Thus the line crosses it 50
        ; pixels to the right of the center, at the corner.
        ; The 68000 has no multiplication of 32 bits, thus the routine multiplies the 2 words of the
        ; slope and adds the products.
        MOVE.W    -daMidH(A6),D6
        SWAP      D6
        CLR.W     D6                            ; the center as a Fixed number
        MOVE.W    -daHeight(A6),D7
        LSR.W     #1,D7
        MOVE.W    -daSlope1+2(A6),D0            ; the fraction
        MULU.W    D7,D0
        MOVE.L    D0,-daLine1(A6)
        MOVE.W    -daSlope1(A6),D0              ; the integer, with its sign
        MULS.W    D7,D0
        ADD.W     D0,-daLine1(A6)
        MOVE.L    D6,D0
        SUB.L     -daLine1(A6),D0
        MOVE.L    D0,-daLine1(A6)
        MOVE.W    -daSlope2+2(A6),D0
        MULU.W    D7,D0
        MOVE.L    D0,-daLine2(A6)
        MOVE.W    -daSlope2(A6),D0
        MULS.W    D7,D0
        ADD.W     D0,-daLine2(A6)
        SUB.L     -daLine2(A6),D6
        MOVE.L    D6,-daLine2(A6)
        ; In which part of the oval are line1 and line2? The flag is negative for the top part,
        ; positive for the bottom part, and 0 for a horizontal direction.
        MOVE.W    daStart(A6),D0
        CMPI.W    #180,D0
        BGE.S     DrawArc.west1
        SUBI.W    #90,D0                        ; 0 to 89 is up, 91 to 179 is down
        BRA.S     DrawArc.flag1
DrawArc.west1:
        SUBI.W    #270,D0                       ; 180 to 269 is down, 271 to 359 is up
        NEG.W     D0
DrawArc.flag1:
        MOVE.W    D0,-daFlag1(A6)
        MOVE.W    -daStopAngle(A6),D0
        CMPI.W    #180,D0
        BGE.S     DrawArc.west2
        SUBI.W    #90,D0
        BRA.S     DrawArc.flag2
DrawArc.west2:
        SUBI.W    #270,D0
        NEG.W     D0
DrawArc.flag2:
        MOVE.W    D0,-daFlag2(A6)
        ; Can the loop ignore the top part? Yes, if the arc is 180 degrees from 90, or if it is
        ; smaller and line1 and line2 do not go up.
        MOVE.W    daArcAngle(A6),D0
        CMPI.W    #180,D0
        BGT.S     DrawArc.ovals                 ; more than 180: it is in the two parts
        BLT.S     DrawArc.small
        CMPI.W    #90,daStart(A6)
        SEQ       -daSkipFlag(A6)
        BRA.S     DrawArc.ovals
DrawArc.small:
        MOVE.W    -daFlag1(A6),D0
        OR.W      -daFlag2(A6),D0
        SPL       -daSkipFlag(A6)               ; the sign is positive only if no flag is negative
        ; Prepare the outer oval.
DrawArc.ovals:
        MOVEA.L   daDstRect(A6),A0
        LEA       -daOuter(A6),A1
        MOVE.W    daOvHt(A6),D1
        MOVE.W    daOvWd(A6),D2
        JSR       InitOval(PC)
        ; The sides of a round rectangle are straight between the corners. The ovals must not move
        ; on these rows.
        MOVE.W    daOvHt(A6),D0
        ASR.W     #1,D0
        ADD.W     -daOuter+OVALTOP(A6),D0
        MOVE.W    D0,-daSkipTop(A6)             ; top + half the height of the corners
        MOVEA.L   daDstRect(A6),A0
        ADD.W     bottom(A0),D0
        SUB.W     (A0),D0
        SUB.W     daOvHt(A6),D0
        MOVE.W    D0,-daSkipBot(A6)             ; plus the height of the straight sides
        ; For an outline, prepare the inner oval: the pen size smaller on each side. If no area
        ; stays, the shape is solid.
        MOVE.W    #32767,-daInner+OVALTOP(A6)   ; solid: no row is as low as this
        TST.B     daHollow(A6)
        BEQ.S     DrawArc.cursor                ; solid
        MOVEA.L   daDstRect(A6),A0
        MOVEM.W   (A0),D0-D3                    ; D0 = top, D1 = left, D2 = bottom, D3 = right
        MOVE.L    pnSize(A5),D4                 ; height in the high word, width in the low word
        ADD.W     D4,D1
        SUB.W     D4,D3
        CMP.W     D3,D1
        BGE.S     DrawArc.cursor                ; the pen fills the full width
        SWAP      D4                            ; the pen height
        ADD.W     D4,D0
        SUB.W     D4,D2
        CMP.W     D2,D0
        BGE.S     DrawArc.cursor                ; the pen fills the full height
        MOVEM.W   D0-D3,-daTempRect(A6)
        LEA       -daTempRect(A6),A0
        LEA       -daInner(A6),A1
        MOVE.W    daOvHt(A6),D1
        SUB.W     D4,D1                         ; the pen is on 2 sides: subtract its height 2 times
        SUB.W     D4,D1
        MOVE.W    daOvWd(A6),D2
        SWAP      D4                            ; the pen width
        SUB.W     D4,D2
        SUB.W     D4,D2
        JSR       InitOval(PC)
        ; Hide the cursor if it is in the rectangle.
DrawArc.cursor:
        PEA       -daMinRect(A6)
        MOVE.L    portBounds(A5),-(SP)          ; from local to global coordinates
        MOVEA.L   -daSaveA5(A6),A5              ; the A5 of the application. ShieldCursor of this ROM does not use it
        JSR       ShieldCursor(PC)
        MOVEA.L   -daPort(A6),A5
        ; The mask starts at the word of the bitmap that has the left edge.
        MOVE.W    -daMinRect+left(A6),D2
        SUB.W     portBounds+left(A5),D2
        ANDI.W    #$FFF0,D2                     ; 16 pixels are a word
        ADD.W     portBounds+left(A5),D2
        MOVE.W    D2,-daBufLeft(A6)
        TST.B     -daFastFlag(A6)
        BNE.W     SKIPSETUP_DrawArc             ; the fast procedure has no mask
        MOVE.W    -daMinRect+right(A6),D0
        SUB.W     D2,D0
        LSR.W     #5,D0                         ; 32 pixels for each long word
        MOVE.W    D0,-daBufSize(A6)
DrawArc.clear:
        CLR.L     -(SP)                         ; the mask is on the stack, all zeros
        DBF       D0,DrawArc.clear
        MOVE.L    SP,-daMaskBuf(A6)
        ; Prepare each region that is not a rectangle. A rectangle gets a state that is correct for
        ; all rows.
        CLR.W     D5                            ; no such region
        MOVE.W    #-32767,-daStateA+thisV(A6)
        MOVE.W    #32767,-daStateA+nextV(A6)
        CMPI.W    #rgnData,(A2)
        BEQ.S     DrawArc.vis                   ; clipRgn is a rectangle
        ADDQ.W    #2,D5
        MOVEA.L   A2,A0
        LEA       -daStateA(A6),A1
        BSR.S     INITONE_DrawArc
DrawArc.vis:
        MOVE.W    #-32767,-daStateB+thisV(A6)
        MOVE.W    #32767,-daStateB+nextV(A6)
        CMPI.W    #rgnData,(A3)
        BEQ.S     BRECT_DrawArc                 ; visRgn is a rectangle
        ADDQ.W    #4,D5
        MOVEA.L   A3,A0
        LEA       -daStateB(A6),A1
        PEA       BRECT_DrawArc(PC)             ; return address for INITONE_DrawArc

;---------------------------------------------------------------------------------------------------
; INITONE_DrawArc                                                                           $015AC4
;
; Prepares the playback of one region that is not a rectangle. A local routine of DrawArc. For
; clipRgn, DrawArc calls it. For visRgn, DrawArc pushes the address BRECT_DrawArc and falls into it.
; Thus the code from BRECT_DrawArc on is the last part of DrawArc: the remaining set-up, and the
; loop for all rows.
;
; In:    A0.L  the region (not its handle)
;        A1.L  its state record in the frame
;        A6.L  frame of DrawArc
; Out:   SP    lower: the scan line buffer of the region stays on the stack
; Uses:  D0-D2, A0
; Name:  Apple, DrawArc.a:501 of 1984 (INITONE)
; Apple: QuickDraw 1984: DrawArc.a:501-759
;---------------------------------------------------------------------------------------------------
INITONE_DrawArc:
        MOVE.W    -daMinRect+left(A6),D0
        MOVE.W    -daMinRect+right(A6),D1
        MOVE.W    -daBufLeft(A6),D2             ; the code after SKIPSETUP_DrawArc uses D2
        JMP       InitRgn(PC)                   ; it allocates the buffer and returns to DrawArc
BRECT_DrawArc:
        ; If the 2 regions are rectangles, the mask is the same for all rows: ones from the left to
        ; the right of daMinRect.
        MOVE.W    D5,-daRectFlag(A6)
        BNE.S     SKIPSETUP_DrawArc
        MOVEA.L   -daMaskBuf(A6),A0
        MOVE.W    -daMinRect+left(A6),D3
        SUB.W     -daBufLeft(A6),D3
        MOVE.W    -daMinRect+right(A6),D4
        SUB.W     -daBufLeft(A6),D4
        JSR       XorSlab(PC)
SKIPSETUP_DrawArc:
        ; Calculate the address of the first row to draw.
        MOVE.W    -daMinRect+top(A6),D1
        SUB.W     portBounds+top(A5),D1
        MULU.W    portBits+rowBytes(A5),D1
        ADD.L     portBits+baseAddr(A5),D1
        SUB.W     portBounds+left(A5),D2        ; D2 = daBufLeft
        LSR.W     #3,D2                         ; pixels to bytes
        EXT.L     D2
        ADD.L     D2,D1
        MOVE.L    D1,-daDstLeft(A6)
        ; From here on, all horizontal coordinates count from the start of the mask. Only the
        ; integer words of the Fixed numbers change.
        MOVE.W    -daBufLeft(A6),D1
        SUB.W     D1,-daMinRect+left(A6)
        SUB.W     D1,-daMinRect+right(A6)
        SUB.W     D1,-daOuter+LEFTMOSTEDGE(A6)
        SUB.W     D1,-daOuter+RIGHTMOSTEDGE(A6)
        SUB.W     D1,-daInner+LEFTMOSTEDGE(A6)
        SUB.W     D1,-daInner+RIGHTMOSTEDGE(A6)
        SUB.W     D1,-daLine1(A6)
        SUB.W     D1,-daLine2(A6)
        ; Get the loop for the mode.
        MOVE.W    daMode(A6),D2
        TST.B     -daFastFlag(A6)
        BEQ.S     INITONE_DrawArc.slow
        JSR       FastSlabMode(PC)              ; black, invert or white
        MOVE.L    A4,-daModeCase(A6)
        ; The fast loops ignore the pattern, but ONESLAB reads it. An odd index gives an address
        ; error there.
        CLR.W     -daPatIndex(A6)
        BRA.W     INITONE_DrawArc.begin
INITONE_DrawArc.slow:
        JSR       SlabMode(PC)                  ; copy, or, xor or bic, with mask and pattern
        MOVE.L    A4,-daModeCase(A6)
        ; Make 16 rows of 32 pixels from the pattern. D7 inverts it, if the mode has bit 2 (modes 12
        ; to 15).
        MOVEQ     #0,D7
        MOVE.W    daMode(A6),D2
        BCLR      #2,D2
        BEQ.S     INITONE_DrawArc.expand
        NOT.L     D7
INITONE_DrawArc.expand:
        MOVE.W    portBounds+left(A5),D2
        MOVEA.L   daPat(A6),A0
        LEA       -daExPat(A6),A1
        MOVEA.L   -daSaveA5(A6),A5              ; PatExpand uses the globals
        JSR       PatExpand(PC)
        MOVEA.L   -daPort(A6),A5
        MOVEQ     #$F,D0
        AND.W     -daMinRect+top(A6),D0         ; row of the pattern = vertical coordinate modulo 16
        LSL.W     #2,D0                         ; 4 bytes for each row
        MOVE.W    D0,-daPatIndex(A6)
        ; The loop for the rows. It starts at the top of the oval, also if the first rows are above
        ; daMinRect. BumpOval calculates each edge from the edge of the row before it.
INITONE_DrawArc.begin:
        MOVE.W    -daOuter+OVALTOP(A6),D7       ; D7 = row
NEXTROW_DrawArc:
        CMP.W     -daSkipTop(A6),D7
        BLT.S     INITONE_DrawArc.bump          ; in the top corners
        CMP.W     -daSkipBot(A6),D7
        BLT.S     INITONE_DrawArc.nobump        ; straight sides: no change
INITONE_DrawArc.bump:
        MOVE.W    D7,-(SP)                      ; BumpOval changes D7
        MOVE.W    D7,D0
        LEA       -daOuter(A6),A3
        JSR       BumpOval(PC)
        MOVE.W    (SP),D0
        LEA       -daInner(A6),A3
        JSR       BumpOval(PC)                  ; no effect on a row without a hole
        MOVE.W    (SP)+,D7
        ; At the center, the arc goes from the top part into the bottom part. Change the sign of the
        ; flags: if line1 was a limit, it is not a limit from here on, and the opposite. The same is
        ; true for line2.
INITONE_DrawArc.nobump:
        CMP.W     -daMidV(A6),D7
        BNE.S     INITONE_DrawArc.check         ; not the center
        TST.B     -daArcFlag(A6)
        BEQ.S     INITONE_DrawArc.check         ; no arc
        NEG.W     -daFlag1(A6)
        NEG.W     -daFlag2(A6)
        CLR.B     -daSkipFlag(A6)               ; do not ignore the bottom part
        MOVE.W    daArcAngle(A6),D0
        CMPI.W    #180,D0
        BGT.S     INITONE_DrawArc.swap          ; more than 180: the arc is in the two parts
        BLT.S     INITONE_DrawArc.acute
        CMPI.W    #270,daStart(A6)
        BNE.S     INITONE_DrawArc.swap
        BRA.W     DONE_DrawArc                  ; 180 degrees from 270: only the top part
INITONE_DrawArc.acute:
        MOVE.W    -daFlag1(A6),D0
        OR.W      -daFlag2(A6),D0
        BPL.W     DONE_DrawArc                  ; not in the bottom part: the arc is complete
        ; A clockwise arc goes to the right in the top part and to the left in the bottom part. Thus
        ; line1 is the left limit above the center and the right limit below it. Interchange line1
        ; and line2, and then line1 is always the left limit.
INITONE_DrawArc.swap:
        MOVE.W    -daFlag1(A6),D0
        MOVE.W    -daFlag2(A6),-daFlag1(A6)
        MOVE.W    D0,-daFlag2(A6)
        MOVE.L    -daLine1(A6),D0
        MOVE.L    -daLine2(A6),-daLine1(A6)
        MOVE.L    D0,-daLine2(A6)
        MOVE.L    -daSlope1(A6),D0
        MOVE.L    -daSlope2(A6),-daSlope1(A6)
        MOVE.L    D0,-daSlope2(A6)
INITONE_DrawArc.check:
        CMP.W     -daMinRect+top(A6),D7
        BLT.W     NODRAW_DrawArc                ; above the rectangle: calculate, but do not draw
        TST.B     -daSkipFlag(A6)
        BNE.W     NEXTPAT_DrawArc               ; the arc is not in this part
        TST.B     -daFastFlag(A6)
        BNE.S     INITONE_DrawArc.nomask
        BSR.W     SEEKMASK_DrawArc              ; get the mask for this row
INITONE_DrawArc.nomask:
        TST.B     -daArcFlag(A6)
        BNE.S     INITONE_DrawArc.arc           ; an arc
        CMP.W     -daInner+OVALTOP(A6),D7
        BLT.W     SOVAL_DrawArc                 ; above the hole: solid
        CMP.W     -daInner+OVALBOT(A6),D7
        BGE.W     SOVAL_DrawArc                 ; below the hole: solid
        BRA.W     HOVAL_DrawArc
        ; An arc. The left limit on this row is the left edge of the oval, or line1 if it is more to
        ; the right. The right limit is the right edge, or line2 if it is more to the left.
INITONE_DrawArc.arc:
        MOVE.W    -daOuter+LEFTMOSTEDGE(A6),D1
        TST.W     -daFlag1(A6)
        BPL.S     INITONE_DrawArc.left          ; line1 is not in this part
        CMP.W     -daLine1(A6),D1
        BGE.S     INITONE_DrawArc.left
        MOVE.W    -daLine1(A6),D1               ; the maximum
INITONE_DrawArc.left:
        MOVE.W    D1,-daOuterLeft(A6)
        MOVE.W    -daOuter+RIGHTMOSTEDGE(A6),D2
        TST.W     -daFlag2(A6)
        BPL.S     INITONE_DrawArc.right         ; line2 is not in this part
        CMP.W     -daLine2(A6),D2
        BLE.S     INITONE_DrawArc.right
        MOVE.W    -daLine2(A6),D2               ; the minimum
INITONE_DrawArc.right:
        MOVE.W    D2,-daOuterRight(A6)
        CMP.W     -daInner+OVALTOP(A6),D7
        BLT.W     SARC_DrawArc                  ; no hole on this row
        CMP.W     -daInner+OVALBOT(A6),D7
        BGE.W     SARC_DrawArc
        ; With a hole: the left part of the ring ends at the hole or at line2. The right part starts
        ; at the hole or at line1.
        MOVE.W    -daInner+LEFTMOSTEDGE(A6),D0
        TST.W     -daFlag2(A6)
        BPL.S     INITONE_DrawArc.inleft
        CMP.W     -daLine2(A6),D0
        BLE.S     INITONE_DrawArc.inleft
        MOVE.W    -daLine2(A6),D0
INITONE_DrawArc.inleft:
        MOVE.W    D0,-daInnerLeft(A6)
        MOVE.W    -daInner+RIGHTMOSTEDGE(A6),D0
        TST.W     -daFlag1(A6)
        BPL.S     INITONE_DrawArc.inright
        CMP.W     -daLine1(A6),D0
        BGE.S     INITONE_DrawArc.inright
        MOVE.W    -daLine1(A6),D0
INITONE_DrawArc.inright:
        MOVE.W    D0,-daInnerRight(A6)
        CMP.W     D2,D1
        BGE.S     INITONE_DrawArc.gap           ; line1 is to the right of line2
        MOVE.W    -daInnerLeft(A6),D2
        BSR.S     ONESLAB                       ; left part of the ring
        MOVE.W    -daInnerRight(A6),D1
        MOVE.W    -daOuterRight(A6),D2
        BRA.W     DOSLAB_DrawArc                ; right part of the ring
        ; line1 is to the right of line2. If the arc is larger than 180 degrees and has line1 and
        ; line2 in this part, the space between them is not in the arc. The 2 sides of that space
        ; are in it. In all other conditions the row is empty.
INITONE_DrawArc.gap:
        MOVE.W    -daFlag1(A6),D0
        AND.W     -daFlag2(A6),D0
        BPL.W     NEXTPAT_DrawArc               ; one of them is not in this part
        CMPI.W    #180,daArcAngle(A6)
        BLE.W     NEXTPAT_DrawArc               ; a small arc: empty
        ; The space can be fully in the left or in the right part of the ring. Then it cuts this
        ; part into 2 pieces, and the row has 3 pieces.
        CMP.W     -daInnerLeft(A6),D2
        BNE.S     INITONE_DrawArc.notleft       ; line2 is not in the left part
        MOVE.W    -daInner+LEFTMOSTEDGE(A6),D2  ; from line1 to the hole
        BRA.S     INITONE_DrawArc.third
INITONE_DrawArc.notleft:
        MOVE.W    -daOuterLeft(A6),D0
        CMP.W     -daInnerRight(A6),D0
        BNE.S     INITONE_DrawArc.sides         ; line1 is not in the right part: 2 pieces
        MOVE.W    -daInner+RIGHTMOSTEDGE(A6),D1 ; from the hole to line2
        MOVE.W    -daOuterRight(A6),D2
INITONE_DrawArc.third:
        BSR.S     ONESLAB
INITONE_DrawArc.sides:
        MOVE.W    -daOuter+LEFTMOSTEDGE(A6),D1
        MOVE.W    -daInnerLeft(A6),D2
        BSR.S     ONESLAB
        MOVE.W    -daInnerRight(A6),D1
        MOVE.W    -daOuter+RIGHTMOSTEDGE(A6),D2
        BRA.S     DOSLAB_DrawArc

;---------------------------------------------------------------------------------------------------
; ONESLAB                                                                                   $015D1A
;
; Draws one horizontal piece of the shape. A local routine of DrawArc. It loads the registers for
; DrawSlab, which returns to the caller. DrawSlab does not draw if the left end is not less than the
; right end.
;
; In:    D1.W  left end, counted from daBufLeft
;        D2.W  right end
;        A6.L  frame of DrawArc
; Out:   none
; Uses:  D0-D3, D6, A0-A4
; Name:  Apple, DrawArc.a:766 of 1984
; Apple: QuickDraw 1984: DrawArc.a:766-795
;---------------------------------------------------------------------------------------------------
ONESLAB:
        MOVEQ     #$3F,D6                       ; the index wraps after 16 rows of 4 bytes
        AND.W     -daPatIndex(A6),D6
        MOVE.L    -daExPat(A6,D6.W),D6          ; D6 = pattern of this row
        LEA       MASKTAB(PC),A0
        MOVEA.L   -daDstLeft(A6),A1
        MOVEA.L   -daMaskBuf(A6),A2
        LEA       -daMinRect(A6),A3             ; the left and right limits
        MOVEA.L   -daModeCase(A6),A4
        JMP       DrawSlab(PC)
SARC_DrawArc:
        ; DrawArc comes here for a row of an arc without a hole. D1 = daOuterLeft, D2 =
        ; daOuterRight.
        CMP.W     D2,D1
        BLT.S     DOSLAB_DrawArc                ; one piece
        ; line1 is to the right of line2, as at .gap above: draw the 2 sides, or no pixel.
        MOVE.W    -daFlag1(A6),D0
        AND.W     -daFlag2(A6),D0
        BPL.S     NEXTPAT_DrawArc               ; one of them is not in this part
        CMPI.W    #180,daArcAngle(A6)
        BLE.S     NEXTPAT_DrawArc               ; a small arc: empty
        MOVE.W    -daOuter+LEFTMOSTEDGE(A6),D1  ; from the left edge to line2
        BSR.S     ONESLAB
        MOVE.W    -daOuterLeft(A6),D1           ; from line1 to the right edge
        MOVE.W    -daOuter+RIGHTMOSTEDGE(A6),D2
        BRA.S     DOSLAB_DrawArc

;---------------------------------------------------------------------------------------------------
; HOVAL_DrawArc                                                                             $015D62
;
; Draws one row of the outline of an oval: the left and the right part of the ring. It is a part of
; the row loop of DrawArc, not a subroutine. The end of the loop and the exit of DrawArc are after
; it.
;
; In:    D7.W  the row
;        A5.L  the port
;        A6.L  frame of DrawArc
; Out:   none
; Uses:  A0. The other registers get their values from the entry of DrawArc back.
; Name:  Apple, DrawArc.a:802 of 1984 (HOVAL)
; Apple: QuickDraw 1984: DrawArc.a:802-843
;---------------------------------------------------------------------------------------------------
HOVAL_DrawArc:
        MOVE.W    -daOuter+LEFTMOSTEDGE(A6),D1
        MOVE.W    -daInner+LEFTMOSTEDGE(A6),D2
        BSR.S     ONESLAB
        MOVE.W    -daInner+RIGHTMOSTEDGE(A6),D1
        MOVE.W    -daOuter+RIGHTMOSTEDGE(A6),D2
        BSR.S     ONESLAB
        BRA.S     NEXTPAT_DrawArc
SOVAL_DrawArc:
        ; A row of an oval without a hole.
        MOVE.W    -daOuter+LEFTMOSTEDGE(A6),D1
        MOVE.W    -daOuter+RIGHTMOSTEDGE(A6),D2
DOSLAB_DrawArc:
        BSR.S     ONESLAB                       ; the last piece of this row
NEXTPAT_DrawArc:
        ; Go to the next row of the pattern and of the bitmap.
        ADDQ.W    #4,-daPatIndex(A6)
        MOVE.W    portBits+rowBytes(A5),D0
        EXT.L     D0
        ADD.L     D0,-daDstLeft(A6)
NODRAW_DrawArc:
        ; Rows above daMinRect come here directly. line1 and line2 must move on each row.
        MOVE.L    -daSlope1(A6),D0
        ADD.L     D0,-daLine1(A6)
        MOVE.L    -daSlope2(A6),D0
        ADD.L     D0,-daLine2(A6)
        ADDQ.W    #1,D7
        CMP.W     -daMinRect+bottom(A6),D7
        BLT.W     NEXTROW_DrawArc               ; more rows
DONE_DrawArc:
        MOVEA.L   -daSaveA5(A6),A5              ; the A5 of the application. ShowCursor of this ROM does not use it
        JSR       ShowCursor(PC)                ; show the cursor again after ShieldCursor
GOHOME_DrawArc:
        ; DrawArc comes directly here when no pixel can change. Then it did not call ShieldCursor.
        MOVEA.L   -daSaveStk(A6),SP             ; release the mask and the region buffers
        MOVEM.L   (SP)+,D0-D7/A1-A5
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #daParams,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SEEKMASK_DrawArc                                                                          $015DC4
;
; Makes the mask for the current row: the intersection of clipRgn and visRgn, as far as they are not
; rectangles. A local routine of DrawArc. The same routine of RgnBlt is faster. For 2 regions, this
; one makes the mask again on each row, also if no region changed.
;
; In:    D7.W  the row
;        A6.L  frame of DrawArc, with daRectFlag and the state records
; Out:   daMaskBuf  address of the mask, which holds the bits for the row
; Uses:  D0, D1, A0-A2
; Name:  Apple, DrawArc.a:852 of 1984 (SEEKMASK)
; Apple: QuickDraw 1984: DrawArc.a:852-893
;---------------------------------------------------------------------------------------------------
SEEKMASK_DrawArc:
        MOVE.W    D7,D0                         ; D0 = row for SeekRgn
        MOVE.W    -daRectFlag(A6),D1            ; an even number, thus directly the index
        MOVE.W    SEEKMASK_DrawArc.cases(PC,D1.W),D1
SeekMaskJump_DrawArc:
        JMP       SEEKMASK_DrawArc.cases(PC,D1.W)
SEEKMASK_DrawArc.cases:
        DC.W      SeekOK_DrawArc-SEEKMASK_DrawArc.cases ; 0  2 rectangles: the mask is the same for all rows
        DC.W      SeekA_DrawArc-SEEKMASK_DrawArc.cases ; 2  only clipRgn
        DC.W      SeekB_DrawArc-SEEKMASK_DrawArc.cases ; 4  only visRgn
        DC.W      SeekAB_DrawArc-SEEKMASK_DrawArc.cases ; 6  the 2 regions
SeekA_DrawArc:
        LEA       -daStateA(A6),A1
SEEKMASK_DrawArc.one:
        JSR       SeekRgn(PC)                   ; one region: its buffer is the mask
        MOVE.L    scanBuf(A1),-daMaskBuf(A6)
SeekOK_DrawArc:
        RTS
SeekB_DrawArc:
        LEA       -daStateB(A6),A1
        BRA.S     SEEKMASK_DrawArc.one
SeekAB_DrawArc:
        LEA       -daStateA(A6),A1
        JSR       SeekRgn(PC)
        LEA       -daStateB(A6),A1
        JSR       SeekRgn(PC)
        ; 2 regions: mask = clipRgn AND visRgn.
        MOVEA.L   -daStateA+scanBuf(A6),A0
        MOVEA.L   -daStateB+scanBuf(A6),A1
        MOVEA.L   -daMaskBuf(A6),A2
        MOVE.W    -daBufSize(A6),D1
SEEKMASK_DrawArc.loop:
        MOVE.L    (A0)+,D0
        AND.L     (A1)+,D0
        MOVE.L    D0,(A2)+
        DBF       D1,SEEKMASK_DrawArc.loop
        RTS

;---------------------------------------------------------------------------------------------------
; InitOval                                                                                  $015E1C
;
; Prepares the state record of an oval for its top row. Then BumpOval moves the edges from row to
; row with additions only. The method: at the vertical distance y from the center, the oval is x to
; the left and x to the right. x * x * (height / width)^2 = r * r - y * y. Here r is the radius,
; height / 2. But the unit of all distances is 1/2 pixel, thus r = height. x starts at 0, in the
; center of the oval.
;
; In:    A0.L  the rectangle
;        A1.L  the state record (OVALSIZE bytes)
;        D1.W  height of the oval. A value below 0 or above the height of the rectangle changes to
;        that limit
;        D2.W  width of the oval, with the same limits
; Out:   the state record
; Uses:  D0-D2, A0
; Name:  Apple, DrawArc.a:898 of 1984
; Apple: QuickDraw 1984: DrawArc.a:898-998
;---------------------------------------------------------------------------------------------------
InitOval:
        MOVE.W    (A0),(A1)                     ; OVALTOP = top
        MOVE.W    bottom(A0),OVALBOT(A1)
        TST.W     D2
        BPL.S     InitOval.height
        CLR.W     D2                            ; the minimum is 0
InitOval.height:
        TST.W     D1
        BPL.S     InitOval.limits
        CLR.W     D1
InitOval.limits:
        MOVE.W    right(A0),D0
        SUB.W     left(A0),D0
        CMP.W     D0,D2
        BLE.S     InitOval.limits2              ; the width is in the limit
        MOVE.W    D0,D2
InitOval.limits2:
        MOVE.W    bottom(A0),D0
        SUB.W     (A0),D0
        CMP.W     D0,D1
        BLE.S     InitOval.edges                ; the height is in the limit
        MOVE.W    D0,D1
        ; The edges are Fixed numbers. They start at the centers of the corner ovals, which are the
        ; same point for a full oval.
InitOval.edges:
        MOVE.W    right(A0),RIGHTMOSTEDGE(A1)
        CLR.W     RIGHTMOSTEDGE+2(A1)
        MOVE.W    left(A0),LEFTMOSTEDGE(A1)
        CLR.W     LEFTMOSTEDGE+2(A1)
        MOVE.W    D2,D0                         ; D0 = 1/2 of the oval width, Fixed
        SWAP      D0
        CLR.W     D0
        LSR.L     #1,D0
        ADD.L     D0,LEFTMOSTEDGE(A1)
        SUB.L     D0,RIGHTMOSTEDGE(A1)
        MOVE.L    #$8000,D0                     ; 1/2, Fixed
        MOVE.L    D0,ONEHALF(A1)                ; BumpOval moves an edge by this
        ADD.L     D0,RIGHTMOSTEDGE(A1)          ; the right edge rounds up and the left edge down: the 2 sides are equal
        ; y of the center of the top row = 1 - height, in units of 1/2 pixel. Then r * r - y * y = 2
        ; * height - 1.
        MOVEQ     #1,D0
        SUB.W     D1,D0
        MOVE.W    D0,OVALY(A1)
        MOVE.W    D1,D0
        EXT.L     D0
        ADD.L     D0,D0
        SUBQ.L    #1,D0
        MOVE.L    D0,RSQYSQ(A1)
        CLR.L     SQUARE(A1)                    ; x * x * (height / width)^2 = 0
        CLR.L     SQUARE+4(A1)
        ; The squares 0, 1, 4, 9 have the differences 1, 3, 5. Thus ODDNUM starts at 1 and increases
        ; by ODDBUMP = 2, each multiplied by (height / width)^2. These numbers have 64 bits: 32 for
        ; the integer and 32 for the fraction.
        CLR.L     -(SP)
        MOVE.W    D1,-(SP)
        MOVE.W    D2,-(SP)
        _FixRatio                               ; height / width
        MOVE.L    (SP),-(SP)                    ; 2 copies: the square
        PEA       ODDNUM(A1)
        _LongMul
        MOVE.L    ODDNUM+4(A1),D0
        ADD.L     D0,D0                         ; 2 times the 64 bits, the low part first
        MOVE.L    D0,ODDBUMP+4(A1)
        MOVE.L    ODDNUM(A1),D0
        ADDX.L    D0,D0                         ; ADDX adds the carry
        MOVE.L    D0,ODDBUMP(A1)
        RTS

;---------------------------------------------------------------------------------------------------
; BumpOval                                                                                  $015EBE
;
; Calculates the left and the right edge of an oval for one row, and prepares the state record for
; the next row. It moves the edges 1/2 pixel at a time, until x * x fits the row. It uses no
; multiplication: to move an edge, it adds the next odd number to the square. The description of
; InitOval gives the mathematics.
;
; There is a bug for flat ovals. The 2 compares use only the integer part of the square. In the
; bottom part, the edges move in only when the square is larger by 1 or more. One step of 1/2 pixel
; changes the square of a flat oval by much less than 1. Thus its bottom rows are too wide. In an
; oval of 342 by 3 pixels, the top row has 256 pixels and the bottom row 280. The source of 1984 has
; the same compares.
;
; In:    D0.W  the row. A row out of the oval has no effect
;        A3.L  the state record
; Out:   LEFTMOSTEDGE and RIGHTMOSTEDGE of the record: the edges for this row, Fixed
; Uses:  D0-D7, A0-A3
; Name:  Apple, DrawArc.a:1003 of 1984
; Apple: QuickDraw 1984: DrawArc.a:1003-1081
;---------------------------------------------------------------------------------------------------
BumpOval:
        CMP.W     (A3)+,D0                      ; OVALTOP
        BLT.S     BumpOval.done                 ; above the oval
        CMP.W     (A3)+,D0                      ; OVALBOT
        BGE.S     BumpOval.done                 ; below the oval
        MOVE.W    (A3),D0                       ; OVALY
        ADDQ.W    #2,(A3)+                      ; one row is 2 units of 1/2 pixel
        ; D1 = RSQYSQ, D2:D3 = SQUARE, D4:D5 = ODDNUM, D6:D7 = ODDBUMP, A0 = left edge, A1 = right
        ; edge, A2 = ONEHALF.
        MOVEM.L   (A3),D1-A2
        BRA.S     BumpOval.while
        ; Top part of the oval: move the edges out until the square is not less than RSQYSQ.
BumpOval.out:
        ADDA.L    A2,A1
        SUBA.L    A2,A0
        ADD.L     D5,D3                         ; the next square, all 64 bits
        ADDX.L    D4,D2
        ADD.L     D7,D5                         ; the next odd number
        ADDX.L    D6,D4
BumpOval.while:
        CMP.L     D1,D2                         ; compare only the integers
        BLT.S     BumpOval.out
        BRA.S     BumpOval.while2
        ; Bottom part of the oval: move the edges in until the square is not more than RSQYSQ.
BumpOval.in:
        SUBA.L    A2,A1
        ADDA.L    A2,A0
        SUB.L     D7,D5                         ; the odd number before this one
        SUBX.L    D6,D4
        SUB.L     D5,D3                         ; the square before this one
        SUBX.L    D4,D2
BumpOval.while2:
        CMP.L     D1,D2
        BGT.S     BumpOval.in
        ; For the next row, y increases by 2. Thus y * y increases by 4 * (y + 1), and RSQYSQ
        ; decreases by that number.
        ADDQ.W    #1,D0
        EXT.L     D0
        ASL.L     #2,D0
        SUB.L     D0,D1                         ; RSQYSQ for the next row
        MOVEM.L   D1-A2,(A3)
BumpOval.done:
        RTS

;---------------------------------------------------------------------------------------------------
; AngleFromSlope                                                                            $015F00
;
; Changes a slope into an angle from 0 to 180 degrees. Trap $A8C4. There is no table for this
; direction. The routine calculates the slope of 0, 1, 2 degrees and more, until the slope is as
; large as the parameter. The code for that is in SlopeFromAngle: this routine jumps into it, with
; the address of Continue in A0 as the return address.
;
; In:    4(SP).L  the slope dh/dv, Fixed. Negative = 0 to 90 degrees, positive = 90 to 180 degrees
; Out:   (SP).W   the angle, 0 to 180
; Uses:  D0-D2, A0
; Apple: QuickDraw 1984: Angles.a:11-34
;---------------------------------------------------------------------------------------------------
AngleFromSlope:
        MOVE.L    4(SP),D0
        SMI       D2                            ; keep the sign
        BPL.S     AngleFromSlope.absolute
        NEG.L     D0
        ; 500 / 65536 is a tolerance: it is less than 1/2 degree. If the slope is larger than that
        ; of a full degree by more than the tolerance, the result is the next degree. Thus most
        ; results are the next higher integer, or the next lower one if the slope is positive.
AngleFromSlope.absolute:
        SUBI.L    #500,D0
        MOVE.L    D0,4(SP)
        LEA       Continue(PC),A0
        MOVEQ     #-1,D1                        ; D1 = angle - 1
ScanAngle_AngleFromSlope:
        ADDQ.W    #1,D1                         ; the next angle
        MOVE.W    D1,D0
        CLR.L     -(SP)                         ; space for the slope, sign bit = 0: positive
        BRA.S     SlopeLookup                   ; returns to Continue

;---------------------------------------------------------------------------------------------------
; Continue                                                                                  $015F22
;
; The last part of AngleFromSlope. The code at SlopeLookup jumps to this address with the slope of
; one angle on the stack. The loop always stops, because the slope of 90 degrees is $7FFFFFFF.
;
; In:    (SP).L    slope of the angle in D1
;        4(SP).L   the return address of AngleFromSlope
;        8(SP).L   the slope that the caller gave, without sign, minus the tolerance
;        D1.W      the angle
;        D2.B      negative if the slope of the caller was negative
; Out:   $C(SP).W  the angle, the result of AngleFromSlope
; Uses:  D0, D1
; Name:  Apple, Angles.a:23 of 1984
; Apple: QuickDraw 1984: Angles.a:23-34
;---------------------------------------------------------------------------------------------------
Continue:
        MOVE.L    8(SP),D0
        CMP.L     (SP)+,D0                      ; the CMP also removes the slope of this angle
        BGT.S     ScanAngle_AngleFromSlope      ; go on with the next angle
        MOVE.W    #180,D0                       ; a positive slope: 180 - angle
        SUB.W     D1,D0
        TST.B     D2
        BPL.S     Continue.result
        MOVE.W    D1,D0                         ; a negative slope: the angle
Continue.result:
        MOVE.L    (SP)+,(SP)                    ; the return address goes to the position of the parameter
        MOVE.W    D0,4(SP)                      ; the function result is above it
        RTS

;---------------------------------------------------------------------------------------------------
; SlopeFromAngle                                                                            $015F3E
;
; Gives the slope of a direction: dh/dv = -65536 * tan(angle), as a Fixed number. Trap $A8BC. 0
; degrees is up, and the angle is modulo 180, because opposite directions have the same slope. A
; table has the tangent of 0 to 90 degrees. The error of a value is 11/65536 at most, at 89 degrees.
; From 0 to 85 degrees it is approximately 1/65536 or less.
;
; In:    4(SP).W  the angle
; Out:   (SP).L   the slope. For 90 degrees it is -$7FFFFFFF, the largest value
; Uses:  D0, A0
; Apple: QuickDraw 1984: Angles.a:45-214
;---------------------------------------------------------------------------------------------------
SlopeFromAngle:
        MOVEA.L   (SP)+,A0
        MOVE.W    (SP)+,D0
        EXT.L     D0
        DIVS.W    #180,D0
        SWAP      D0                            ; the remainder
        TST.W     D0
        BPL.S     SlopeFromAngle.positive
SlopeFromAngle.negative:
        ADDI.W    #180,D0
SlopeFromAngle.positive:
        MOVE.W    #-$8000,(SP)                  ; bit 31 of the result: change the sign at the end
SlopeLookup:
        ; AngleFromSlope comes here with D0 = angle, A0 = return address, and a long word 0 on the
        ; stack for the result.
        CMPI.W    #90,D0
        BLE.S     SlopeFromAngle.integer
        CLR.W     (SP)                          ; more than 90 degrees: the slope is positive
        SUBI.W    #180,D0
        NEG.W     D0                            ; tan(180 - angle) has the same value
        ; The integer part of the tangent: 0 below 45 degrees, 1 below 64 degrees, then a byte from
        ; the table.
SlopeFromAngle.integer:
        CMPI.W    #45,D0
        BLT.S     SlopeFromAngle.fraction
        ADDQ.W    #1,(SP)
        CMPI.W    #64,D0
        BLT.S     SlopeFromAngle.fraction
        MOVE.B    SlopeFromAngle.ints-63(PC,D0.W),1(SP)
        BPL.S     SlopeFromAngle.fraction       ; 90 degrees: the byte is $FF
        ORI.B     #$7F,(SP)                     ; the largest integer, $7FFF. Bit 7, the sign, stays
SlopeFromAngle.fraction:
        ADD.W     D0,D0                         ; 2 bytes for each word
        MOVE.W    SlopeFromAngle.fractions(PC,D0.W),2(SP)
        BCLR      #7,(SP)                       ; is there a sign to change?
        BEQ.S     SlopeFromAngle.exit
        NEG.L     (SP)
SlopeFromAngle.exit:
        JMP       (A0)
SlopeFromAngle.ints:
        DC.B      1                             ; 63 degrees: not used, code starts at 64
        DC.B      2,2,2,2,2,2,2,2               ; 64 to 71
        DC.B      3,3,3,3                       ; 72 to 75
        DC.B      4,4,4                         ; 76 to 78
        DC.B      5,5,6,7,8,9                   ; 79 to 84
        DC.B      11,14,19,28,57                ; 85 to 89
        DC.B      $FF                           ; 90: as large as possible
SlopeFromAngle.fractions:
        DC.W      $0000,$0478,$08F1,$0D6B,$11E7 ; 0 to 4 degrees: fraction of tan(angle) * 65536
        DC.W      $1666,$1AE8,$1F6F,$23FA,$288C ; 5 to 9
        DC.W      $2D24,$31C3,$366A,$3B1A,$3FD4 ; 10 to 14
        DC.W      $4498,$4968,$4E44,$532E,$5826 ; 15 to 19
        DC.W      $5D2D,$6245,$676E,$6CAA,$71FB ; 20 to 24
        DC.W      $7760,$7CDC,$8270,$881E,$8DE7 ; 25 to 29
        DC.W      $93CD,$99D2,$9FF7,$A640,$ACAD ; 30 to 34
        DC.W      $B341,$B9FF,$C0E9,$C802,$CF4E ; 35 to 39
        DC.W      $D6CF,$DE8A,$E681,$EEB9,$F737 ; 40 to 44
        DC.W      $0000,$0919,$1287,$1C51,$267F ; 45 to 49
        DC.W      $3117,$3C22,$47AA,$53B9,$605B ; 50 to 54
        DC.W      $6D9B,$7B89,$8A35,$99AF,$AA0E ; 55 to 59
        DC.W      $BB68,$CDD6,$E177,$F66E,$0CE1 ; 60 to 64
        DC.W      $24FE,$3EFC,$5B19,$799F,$9AE7 ; 65 to 69
        DC.W      $BF5B,$E77A,$13E3,$4556,$7CC7 ; 70 to 74
        DC.W      $BB68,$02C2,$54DB,$B462,$2501 ; 75 to 79
        DC.W      $ABD9,$5051,$1D88,$24F3,$83AD ; 80 to 84
        DC.W      $6E17,$4CF5,$14BD,$A2D7,$4A30 ; 85 to 89
        DC.W      $FFFF                         ; 90

;---------------------------------------------------------------------------------------------------
; PtToAngle                                                                                 $016062
;
; Gives the angle of a point, seen from the center of a rectangle. Trap $A8C3. 0 degrees is up, 90
; is to the right. The angle is relative to the rectangle, as in DrawArc: the corner at the top
; right is always 45 degrees. Thus a program can use the result with PaintArc.
;
; There is a fault, the same as in DrawArc: the center is (top + bottom) / 2 in signed words. If the
; sum is more than 32767, the center and the angle are wrong. The same occurs for left + right.
;
; In:    4(SP).L   address of the result, a word
;        8(SP).L   the point, v in the high word and h in the low word
;        $C(SP).L  address of the rectangle
; Out:   the word at the address: the angle, 0 to 359. It is 0 if the point is in the center
; Uses:  D0-D2, A0
; Apple: QuickDraw 1984: Angles.a:217-289
;---------------------------------------------------------------------------------------------------
PtToAngle:
        LINK.W    A6,#0
        MOVEM.L   D6-D7/A4,-(SP)
        MOVEA.L   ptaRect(A6),A4
        MOVE.W    bottom(A4),D0
        ADD.W     (A4),D0
        ASR.W     #1,D0                         ; vertical center
        MOVE.W    ptaPoint(A6),D1
        SUB.W     D0,D1                         ; D1 = dv, positive = below the center
        MOVE.W    right(A4),D0
        ADD.W     left(A4),D0
        ASR.W     #1,D0                         ; horizontal center
        MOVE.W    ptaPoint+h(A6),D7
        SUB.W     D0,D7                         ; D7 = dh, positive = to the right
        BNE.S     PtToAngle.slope
        ; The point is directly above or below the center.
        TST.W     D1
        BLE.S     PtToAngle.zero                ; above it, or the center: 0
        MOVE.W    #180,D0
        BRA.S     PtToAngle.store
        ; The angle is that of the slope dh/dv, multiplied by height / width. This makes the sides
        ; of the rectangle equal, as DrawArc does in the opposite direction.
PtToAngle.slope:
        CLR.L     -(SP)
        MOVE.W    D7,-(SP)
        MOVE.W    D1,-(SP)
        _FixRatio                               ; dh / dv. If dv = 0, it is $7FFFFFFF with the sign of dh
        MOVE.L    (SP)+,D6
        CLR.L     -(SP)
        MOVE.W    bottom(A4),D0
        SUB.W     (A4),D0
        MOVE.W    D0,-(SP)
        MOVE.W    right(A4),D0
        SUB.W     left(A4),D0
        MOVE.W    D0,-(SP)
        _FixRatio                               ; height / width
        MOVE.L    (SP)+,D0
        CLR.L     -(SP)
        MOVE.L    D6,-(SP)
        MOVE.L    D0,-(SP)
        _FixMul
        MOVE.L    (SP)+,D0
        CLR.W     -(SP)
        MOVE.L    D0,-(SP)
        JSR       AngleFromSlope(PC)            ; 0 to 180: the right side
        MOVE.W    (SP)+,D0
        TST.W     D7
        BPL.S     PtToAngle.store               ; the point is on the right
        ADDI.W    #180,D0                       ; on the left: the opposite direction
        CMPI.W    #360,D0
        BNE.S     PtToAngle.store
PtToAngle.zero:
        CLR.W     D0
PtToAngle.store:
        MOVEA.L   ptaAngle(A6),A0
        MOVE.W    D0,(A0)
        MOVEM.L   (SP)+,D6-D7/A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$C,SP
        JMP       (A0)
