; DrawArc.s
; Draws all shapes of QuickDraw that have curves
; $02162E-$021D7C
;
; This introduction is about 2 groups of files in `rom.s`: the arcs, and the ovals with the sort of
; points. The start of StdPoly.s tells about the calls for round rectangles.
;
; DrawArc draws all shapes that have curves, on the current device. InitOval and BumpOval calculate
; the edges of an oval row by row. PutOval also uses these 2, for the outline in an open region.
;
; ONE ROUTINE FOR ALL SHAPES. The standard routines StdOval, StdArc and StdRRect
; (StdRRect.s) call DrawArc. An oval is a round rectangle with corners as large as the
; rectangle. An oval or a round rectangle is also an arc of 360 degrees. An argument tells DrawArc
; to draw only an outline, as thick as the pen.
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
; Each row starts from the row before it. Thus DrawArc starts at the top of the oval, also if it
; does not draw there. On the straight sides of a round rectangle it does not call BumpOval.
;
; HOW DrawArc WORKS.
;
;     1. BITSTOPIX gives the PixMap of the destination. ColorMap prepares the mode and the 2 colors.
;     2. RSect calculates the part of the rectangle that can show. If there is none, it stops.
;     3. For an arc, it finds line1 and line2, which go from the center to the ends of the arc. It
;        calculates their slopes, and where they cross the top of the rectangle.
;     4. It prepares the record of the oval. For an outline, it prepares a second one for the hole.
;     5. If the destination is the screen, ShieldCursor hides the cursor if it is there.
;     6. GETSEEK selects a routine that makes the mask of a row from clipRgn and visRgn
;        (GETSEEK.s). PatExpand makes the pattern in the depth of the destination, and
;        SlabMode gives the loop for the mode (DrawSlab.s).
;     7. For each row, it moves the edges, gets the mask, and draws the parts of the row with
;        DrawSlab. A row has a maximum of 3 parts.
;
; A faster procedure has no mask and no pattern in step 6. DrawArc uses it if the pattern is black
; or white, clipRgn is a rectangle, and the necessary part of visRgn is a rectangle. The mode must
; not be an arithmetic one or the highlight. In a color port the test for black or white is almost
; never true, thus the faster procedure is for a GrafPort.
;
; At the center, an arc goes from the top part into the bottom part. There, line1 and line2 change
; their functions: the left limit becomes the right limit.
;
; THE STACK FRAME. The first part of the frame, with the names qfXXX, is the same as in DrawLine and
; StretchBits. Thus ColorMap, PatExpand and GETSEEK can use it through A6. The names qaXXX are for
; the values that only DrawArc has.
;
; The files from StdOval.s to PutRgn.s have 2 parts. The first part has the calls for ovals and for
; arcs, such as PaintOval and FrameArc. The second part has 3 routines for the points of a region.
;
; OVALS AND ARCS. Each call sets a verb and goes to the grafProcs of the port, or to StdOval or
; StdArc. These 2 record the shape in an open picture, and STDDEVLOOP calls their draw routine for
; each screen. DrawArc draws the 2 shapes. For it, an oval is a round rectangle with corners as
; large as the rectangle, and also an arc of 360 degrees.
;
; The frame of an oval also goes into an open region (PutOval). An arc does not.
; The frame of an arc is only the curve, and the other verbs draw the full wedge, with the center.
;
; THE ANGLES of an arc are in degrees. 0 is up, and a positive arc goes clockwise. They are relative
; to the rectangle: 45 degrees is always the direction of its top right corner. The routines that
; calculate with angles are in AngleFromSlope.s and PtToAngle.s.
;
; THE POINTS OF A REGION. While a region is open, rgnBuf has its points in 4 bytes each, v and then
; h. They are the inversion points of StdPoly.s.
;
;     SortPoints    sorts them by v, and then by h.
;     CullPoints    removes pairs of equal points, because 2 changes at one position have no effect.
;     PutRgn        adds the points of a complete region to the buffer.
;
; CloseRgn and MapRgn call SortPoints and CullPoints. InsetRgn calls only SortPoints. PutRgn is for
; MapRgn, and for the frame of a region while a different region is open.
;
; FAULTS. DrawArc has faults.

;---------------------------------------------------------------------------------------------------
; DrawArc                                                                                   $02162E
;
; Draws all shapes of QuickDraw that have curves: ovals, round rectangles, arcs and wedges, full or
; as an outline. It goes down row by row. An oval state record gives the left and the right edge of
; the outer oval on each row. A different record gives the hole of an outline. For an arc, line1 and
; line2 go from the center to the ends of the arc and cut the row. DrawSlab draws the parts that
; stay, through the mask. This part prepares all values. The loop starts at NEXTROW_DrawArc.
;
; The start of the frame, up to qfHilitColor, is the same as in DrawLine, StretchBits and RgnBlt,
; because ColorMap, GETSEEK and PatExpand use them.
;
; There is a fault: the center is (top + bottom) / 2 in signed words. If the sum is more than 32767
; or less than -32768, the lines of an arc start at an incorrect point. The same occurs for left +
; right. Apple's later source corrects this (DrawArc.a:322-332).
;
; In:    4(SP).W   arcAngle in degrees, negative = counterclockwise
;        6(SP).W   startAngle in degrees, 0 = up
;        8(SP).L   address of the pattern, or of the handle of a PixPat in a color port
;        $C(SP).W  transfer mode. The routine sets the bit for a pattern. Good modes are 8 to 15,
;                  $28 to $2F, and $3A, the highlight
;        $E(SP).W  height of the corner ovals
;        $10(SP).W width of the corner ovals
;        $12(SP).B not zero: only an outline, as thick as the pen
;        $14(SP).L address of the rectangle
;        A5.L      address of the pointer to the QuickDraw globals
; Out:   HiliteMode  bit 7 is set: no highlight for the next call
; Uses:  A0
; Map:   DRAWARC
; Apple: QuickDraw/DrawArc.a:70-760
;---------------------------------------------------------------------------------------------------
DrawArc:
        LINK.W    A6,#-qaBounds
        MOVEM.L   D0-D7/A1-A4,-(SP)
        MOVE.L    SP,-qaSaveSP(A6)              ; the masks go below, with different sizes
        CLR.L     -qfDstMaskBuf(A6)             ; no source, thus no mask for one
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A4                       ; A4 = the port
        TST.W     pnVis(A4)
        BLT.W     GOHOME_DrawArc                ; the pen is hidden
        ; Values for a drawing without a pattern. The fast loops ignore the pattern, but
        ; ONESLAB reads it.
        LEA       -qfExPat(A6),A0               ; the pattern is at some address that is safe to read
        MOVE.L    A0,(A0)
        CLR.W     -qfPatVPos(A6)
        CLR.W     -qfPatVMask(A6)
        MOVE.W    #1,-qfPatRow(A6)              ; each row adds 1, and the mask 0 makes it 0 again
        ; A stack address that is a multiple of 4 makes the long words of the masks fast.
        MOVE.L    SP,D1
        BTST      #1,D1                         ; SP is always even
        BEQ.S     DrawArc.STKOK
        CLR.W     -(SP)
DrawArc.STKOK:
        LEA       portBits(A4),A1
        LEA       -qfDstPix(A6),A2
        JSR       ([$1A08.W,ZA0,ZA0.W])         ; trap $AB02: BITSTOPIX makes a PixMap from the bitmap or from the PixMap of the port
        MOVE.L    D1,-qaBounds(A6)              ; top left corner of the bounds
        LEA       SHFTTBL(PC),A0
        MOVE.W    pixelSize-qfDstPix(A6),D0
        MOVEQ     #0,D1                         ; the depth, 1 to 8, becomes a shift, 0 to 3
        MOVE.B    0(A0,D0.W),D1
        MOVE.W    D1,-qfDstShift(A6)
        ; Examine the mode. The routine sets bit 3, the bit for a pattern. An arithmetic mode has
        ; bit 5.
        MOVE.L    daPat(A6),-qfLocPat(A6)
        MOVE.W    daMode(A6),D0
        BSET      #3,D0
        MOVEQ     #$10,D1
        BTST      #5,D0                         ; an arithmetic mode?
        BEQ.S     DrawArc.noRith
        CMPI.W    #$3A,D0
        BEQ.S     DrawArc.ok                    ; the highlight is good
        MOVEQ     #$30,D1
DrawArc.noRith:
        CMP.W     D1,D0                         ; D1 = the last mode that is possible
        BGT.W     GOHOME_DrawArc                ; this mode does not exist
DrawArc.ok:
        MOVE.W    D0,-qfLocMode(A6)             ; the mode, for ColorMap
        TST.W     portBits+rowBytes(A4)
        SMI       -qfNewPat(A6)                 ; -1 in a color port: the pattern is a PixPat
        CLR.B     -qfPixSrc(A6)                 ; no source with colors
        CLR.B     -qfMultiColor(A6)             ; only the two colors of the port
        JSR       ([$1A10.W,ZA0,ZA0.W])         ; trap $AB04: ColorMap changes the mode and gives the 2 pixels
        MOVEA.L   clipRgn(A4),A2
        MOVEA.L   (A2),A2                       ; A2 = the clip region
        MOVEA.L   visRgn(A4),A3
        MOVEA.L   (A3),A3                       ; A3 = the visible region
        ; The part of the rectangle that can show.
        MOVE.L    daDstRect(A6),-(SP)
        PEA       bounds-qfDstPix(A6)
        PEA       rgnBBox(A2)
        PEA       rgnBBox(A3)
        MOVE.W    #4,-(SP)                      ; 4 rectangles
        PEA       -qaMinRect(A6)
        JSR       ([$1A84.W,ZA0,ZA0.W])         ; trap $AB21: RSect
        BEQ.W     GOHOME_DrawArc                ; no pixel to draw
        ; Fast loops are possible if a rectangle clips, and if the pattern is fully black or white.
        CLR.B     -qaFast(A6)
        CMPI.W    #rgnData,(A2)                 ; a region of 10 bytes is a rectangle
        BNE.S     DrawArc.FLAGOK                ; clipRgn is not
        CMPI.W    #rgnData,(A3)
        BEQ.S     DrawArc.CKPAT                 ; the 2 regions are rectangles
        ; The visible region is not a rectangle, but its part in qaMinRect can be one.
        MOVE.L    visRgn(A4),-(SP)
        PEA       -qaMinRect(A6)
        JSR       ([$1AA4.W,ZA0,ZA0.W])         ; trap $AB29: TrimRect
        BLT.W     GOHOME_DrawArc                ; that part is empty
        BGT.S     DrawArc.FLAGOK                ; no rectangle
DrawArc.CKPAT:
        BTST      #5,1-qfLocMode(A6)            ; is the pattern black or white?
        BNE.S     DrawArc.FLAGOK                ; an arithmetic mode has no fast loop
        ; In a color port, qfLocPat has the address of a PixPat handle. The test compares this
        ; handle with the next field of the port, thus it does not find black or white. Apple's
        ; later source reads the pattern (DrawArc.a:244-254).
        MOVEA.L   -qfLocPat(A6),A0
        MOVE.L    (A0)+,D0
        CMP.L     (A0)+,D0                      ; are the 2 long words the same?
        BNE.S     DrawArc.FLAGOK
        NOT.L     D0
        BEQ.S     DrawArc.YESFLAG               ; all ones: black
        NOT.L     D0
        BNE.S     DrawArc.FLAGOK                ; not all zeros: not white
        EORI.W    #4,-qfLocMode(A6)             ; white: the opposite mode with black gives the same
DrawArc.YESFLAG:
        ST        -qaFast(A6)                   ; the loops are fast: no mask and no pattern
        MOVEQ     #7,D0
        AND.W     -qfLocMode(A6),D0
        MOVE.B    DrawArc.MODEMAP(PC,D0.W),D0
        BMI.W     GOHOME_DrawArc                ; this mode does not change a pixel
        MOVE.W    D0,-qfLocMode(A6)
        BRA.S     DrawArc.FLAGOK
DrawArc.MODEMAP:
        DC.B      0                             ; patCopy with black: black
        DC.B      0                             ; patOr with black: black
        DC.B      1                             ; patXor with black: invert
        DC.B      2                             ; patBic with black: white
        DC.B      2                             ; notPatCopy with black: white
        DC.B      $FF,$FF,$FF                   ; notPatOr, notPatXor, notPatBic with black: no change
DrawArc.FLAGOK:
        CLR.B     -qaSkipFlag(A6)
        MOVE.W    daArcAngle(A6),D0
        BEQ.W     GOHOME_DrawArc                ; an arc of 0 degrees
        BPL.S     DrawArc.POSANG
        ADD.W     D0,daStart(A6)                ; negative: start at the other end
        NEG.W     D0
        MOVE.W    D0,daArcAngle(A6)
DrawArc.POSANG:
        CMPI.W    #360,D0                       ; the angle is positive
        SLT       -qaArcFlag(A6)
        BGE.W     DrawArc.NOTARC                ; a full oval: line1 and line2 are not necessary
        MOVE.W    daStart(A6),D0
        EXT.L     D0
        DIVS.W    #360,D0
        SWAP      D0                            ; the remainder
        TST.W     D0
        BPL.S     DrawArc.STARTOK
        ADDI.W    #360,D0
DrawArc.STARTOK:
        MOVE.W    D0,daStart(A6)                ; the start is from 0 to 359
        ADD.W     daArcAngle(A6),D0
        CMPI.W    #360,D0
        BLT.S     DrawArc.STOPOK
        SUBI.W    #360,D0
DrawArc.STOPOK:
        MOVE.W    D0,-qaStopAngle(A6)           ; the stop is from 0 to 359
        ; Find the center and the size of the rectangle.
        MOVEA.L   daDstRect(A6),A0
        MOVE.W    (A0),D0
        ADD.W     bottom(A0),D0
        ASR.W     #1,D0
        MOVE.W    D0,-qaMidV(A6)
        MOVE.W    left(A0),D0
        ADD.W     right(A0),D0
        ASR.W     #1,D0
        MOVE.W    D0,-qaMidH(A6)
        MOVE.W    right(A0),D0
        SUB.W     left(A0),D0
        MOVE.W    D0,-qaWidth(A6)
        MOVE.W    bottom(A0),D0
        SUB.W     (A0),D0
        MOVE.W    D0,-qaHeight(A6)
        CLR.L     -(SP)
        MOVE.W    -qaWidth(A6),-(SP)
        MOVE.W    -qaHeight(A6),-(SP)
        JSR       ([$FA4.W,ZA0,ZA0.W])          ; _FixRatio
        MOVE.L    (SP)+,D7                      ; width / height
        ; The slope is the horizontal movement of line1 or line2 for each row. QuickDraw adjusts the
        ; angles to the rectangle: 45 degrees is always the corner. SlopeFromAngle gives the slope
        ; for equal sides. Thus the routine multiplies it by width / height.
        CLR.L     -(SP)
        MOVE.W    daStart(A6),-(SP)
        JSR       ([$10F0.W,ZA0,ZA0.W])         ; _SlopeFromAngle
        MOVE.L    (SP)+,D0
        CLR.L     -(SP)
        MOVE.L    D0,-(SP)
        MOVE.L    D7,-(SP)
        JSR       ([$FA0.W,ZA0,ZA0.W])          ; _FixMul
        MOVE.L    (SP)+,-qaSlope1(A6)
        CLR.L     -(SP)
        MOVE.W    -qaStopAngle(A6),-(SP)
        JSR       ([$10F0.W,ZA0,ZA0.W])         ; _SlopeFromAngle
        MOVE.L    (SP)+,D0
        CLR.L     -(SP)
        MOVE.L    D0,-(SP)
        MOVE.L    D7,-(SP)
        JSR       ([$FA0.W,ZA0,ZA0.W])          ; _FixMul
        MOVE.L    (SP)+,-qaSlope2(A6)
        ; line1 and line2 start at the top of the rectangle: center - slope * (height / 2). For 45
        ; degrees and an even height, this is almost the top right corner. The routine multiplies
        ; the 2 words of the slope and adds the products.
        MOVE.W    -qaMidH(A6),D6
        SWAP      D6
        CLR.W     D6                            ; the center as a Fixed number
        MOVE.W    -qaHeight(A6),D7
        LSR.W     #1,D7
        MOVE.W    2-qaSlope1(A6),D0             ; the fraction
        MULU.W    D7,D0
        MOVE.L    D0,-qaLine1(A6)
        MOVE.W    -qaSlope1(A6),D0              ; the integer, with its sign
        MULS.W    D7,D0
        ADD.W     D0,-qaLine1(A6)
        MOVE.L    D6,D0
        SUB.L     -qaLine1(A6),D0               ; line1 at the top
        MOVE.L    D0,-qaLine1(A6)
        MOVE.W    2-qaSlope2(A6),D0
        MULU.W    D7,D0
        MOVE.L    D0,-qaLine2(A6)
        MOVE.W    -qaSlope2(A6),D0
        MULS.W    D7,D0
        ADD.W     D0,-qaLine2(A6)
        SUB.L     -qaLine2(A6),D6               ; line2 at the top
        MOVE.L    D6,-qaLine2(A6)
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
        MOVE.W    D0,-qaFlag1(A6)
        MOVE.W    -qaStopAngle(A6),D0
        CMPI.W    #180,D0
        BGE.S     DrawArc.west2
        SUBI.W    #90,D0                        ; 0 to 89 is up, 91 to 179 is down
        BRA.S     DrawArc.flag2
DrawArc.west2:
        SUBI.W    #270,D0                       ; 180 to 269 is down, 271 to 359 is up
        NEG.W     D0
DrawArc.flag2:
        MOVE.W    D0,-qaFlag2(A6)
        ; Can the loop ignore the top part? Yes, if the arc is 180 degrees from 90, or if it is
        ; smaller and line1 and line2 do not go up.
        MOVE.W    daArcAngle(A6),D0
        CMPI.W    #180,D0
        BGT.S     DrawArc.NOTARC                ; more than 180: it is in the two parts
        BLT.S     DrawArc.ACUTE
        CMPI.W    #90,daStart(A6)
        SEQ       -qaSkipFlag(A6)
        BRA.S     DrawArc.NOTARC
DrawArc.ACUTE:
        MOVE.W    -qaFlag1(A6),D0               ; less than 180 degrees
        OR.W      -qaFlag2(A6),D0
        SPL       -qaSkipFlag(A6)               ; the sign is positive only if no flag is negative
        ; Prepare the outer oval.
DrawArc.NOTARC:
        MOVEA.L   daDstRect(A6),A0
        LEA       -qaOuter(A6),A1
        MOVE.W    daOvHt(A6),D1
        MOVE.W    daOvWd(A6),D2
        JSR       InitOval(PC)
        ; The sides of a round rectangle are straight between the corners. The ovals must not move
        ; on these rows.
        MOVE.W    daOvHt(A6),D0
        ASR.W     #1,D0
        ADD.W     -qaOuter(A6),D0
        MOVE.W    D0,-qaSkipTop(A6)             ; top + half the height of the corners
        MOVEA.L   daDstRect(A6),A0
        ADD.W     bottom(A0),D0
        SUB.W     (A0),D0
        SUB.W     daOvHt(A6),D0
        MOVE.W    D0,-qaSkipBot(A6)             ; plus the height of the straight sides
        ; For an outline, prepare the inner oval: the pen size smaller on each side. If no area
        ; stays, the shape is solid.
        MOVE.W    #32767,-qaInner(A6)           ; solid: no row is as low as this
        TST.B     daHollow(A6)
        BEQ.S     DrawArc.SOLID                 ; solid
        MOVEA.L   daDstRect(A6),A0
        MOVEM.W   (A0),D0-D3                    ; D0 = top, D1 = left, D2 = bottom, D3 = right
        MOVE.L    pnSize(A4),D4
        ADD.W     D4,D1
        SUB.W     D4,D3
        CMP.W     D3,D1
        BGE.S     DrawArc.SOLID                 ; the pen fills the full width
        SWAP      D4                            ; the pen height
        ADD.W     D4,D0
        SUB.W     D4,D2
        CMP.W     D2,D0
        BGE.S     DrawArc.SOLID                 ; the pen fills the full height
        MOVEM.W   D0-D3,-qaTempRect(A6)
        LEA       -qaTempRect(A6),A0
        LEA       -qaInner(A6),A1
        MOVE.W    daOvHt(A6),D1
        SUB.W     D4,D1                         ; the pen is on 2 sides: subtract its height 2 times
        SUB.W     D4,D1
        MOVE.W    daOvWd(A6),D2
        SWAP      D4                            ; the pen width
        SUB.W     D4,D2
        SUB.W     D4,D2
        JSR       InitOval(PC)
        ; Hide the cursor if it is in the rectangle and the destination is the screen of the current
        ; device.
DrawArc.SOLID:
        MOVEA.L   TheGDevice,A0
        MOVEA.L   (A0),A0
        MOVEA.L   gdPMap(A0),A0
        MOVEA.L   (A0),A0
        MOVE.L    (A0),D0                       ; the address of its pixels
        CMP.L     -qfDstPix(A6),D0
        SEQ       -qaOnScreen(A6)               ; -1: the destination is this screen
        BNE.S     NOTSCREEN_DrawArc             ; not on this screen: the cursor cannot be there
        PEA       -qaMinRect(A6)
        MOVE.L    -qaBounds(A6),-(SP)           ; from local to global coordinates
        JSR       ([$F54.W,ZA0,ZA0.W])          ; _ShieldCursor
NOTSCREEN_DrawArc:
        ; qfBufLeft = the pixel at the start of the long word that has the left edge of qaMinRect.
        ; The masks start there.
        MOVE.W    -qfDstShift(A6),D5
        MOVE.W    left-qaMinRect(A6),D2
        SUB.W     bounds+left-qfDstPix(A6),D2
        EXT.L     D2
        LSL.L     D5,D2                         ; pixels to bits
        ANDI.W    #$FFE0,D2                     ; 32 bits are a long word
        MOVE.L    D2,D0
        LSR.L     #3,D0                         ; bits to bytes
        MOVE.W    D0,-qfPatHPos(A6)             ; a large pattern starts at the left edge of the bitmap
        LSR.L     D5,D2                         ; bits to pixels
        ADD.W     bounds+left-qfDstPix(A6),D2
        MOVE.W    D2,-qfBufLeft(A6)
        TST.B     -qaFast(A6)
        BNE.W     SKIPSETUP_DrawArc             ; the fast loops have no mask
        ; Make the mask for one row on the stack, all zeros. It has the depth of the destination.
        MOVE.W    right-qaMinRect(A6),D0
        SUB.W     D2,D0
        LSR.W     #5,D0                         ; 32 pixels for each long word of 1 bit
        ADDQ.W    #1,D0
        LSL.W     D5,D0                         ; * the depth
        SUBQ.W    #1,D0
        MOVE.W    D0,-qfBufSize(A6)
DrawArc.CLRMASK:
        CLR.L     -(SP)                         ; the mask is on the stack
        DBF       D0,DrawArc.CLRMASK
        MOVE.L    SP,-qfRgnBuf(A6)
        ; Prepare each region that is not a rectangle. A rectangle gets a state that is correct for
        ; all rows.
        CLR.W     D5                            ; no such region
        MOVE.W    #-$7FFF,thisV-qfStateA(A6)
        MOVE.W    #$7FFF,nextV-qfStateA(A6)
        CMPI.W    #rgnData,(A2)
        BEQ.S     DrawArc.ARECT                 ; clipRgn is a rectangle
        ADDQ.W    #2,D5
        MOVEA.L   A2,A0
        LEA       -qfStateA(A6),A1
        BSR.S     INITONE_DrawArc
DrawArc.ARECT:
        MOVE.W    #-$7FFF,thisV-qfStateB(A6)
        MOVE.W    #$7FFF,nextV-qfStateB(A6)
        CMPI.W    #rgnData,(A3)
        BEQ.S     BRECT_DrawArc                 ; visRgn is a rectangle
        ADDQ.W    #4,D5
        MOVEA.L   A3,A0
        LEA       -qfStateB(A6),A1
        PEA       BRECT_DrawArc(PC)             ; the return address for INITONE_DrawArc, which follows

;---------------------------------------------------------------------------------------------------
; INITONE_DrawArc                                                                           $0219FA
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
; Apple: QuickDraw/Classic/DrawArc.m.a:535-538
;---------------------------------------------------------------------------------------------------
INITONE_DrawArc:
        MOVE.W    left-qaMinRect(A6),D0
        MOVE.W    right-qaMinRect(A6),D1
        MOVE.W    -qfBufLeft(A6),D2
        JMP       InitRgn(PC)                   ; it allocates the buffer and returns to DrawArc
BRECT_DrawArc:
        ; If the 2 regions are rectangles, the mask is the same for all rows: ones from the left to
        ; the right of qaMinRect.
        MOVE.W    D5,-qfRectFlag(A6)
        BNE.S     INITONE_DrawArc.NOTRECT       ; a routine makes the mask for each row
        MOVEA.L   -qfRgnBuf(A6),A0
        MOVE.W    left-qaMinRect(A6),D3
        SUB.W     -qfBufLeft(A6),D3
        MOVE.W    right-qaMinRect(A6),D4
        SUB.W     -qfBufLeft(A6),D4
        MOVE.W    -qfDstShift(A6),D0
        JSR       ([$1AA8.W,ZA0,ZA0.W])         ; trap $AB2A: XorSlab. The mask was 0, thus it sets the bits
        ; If only one region is not a rectangle, and the depth is 1, its buffer is the mask. Thus
        ; SeekRgn writes directly into the mask, and no copy is necessary.
INITONE_DrawArc.NOTRECT:
        TST.W     -qfDstShift(A6)
        BNE.S     INITONE_DrawArc.BOK
        CMPI.W    #2,D5
        BNE.S     INITONE_DrawArc.AOK           ; not only the clip region
        MOVE.L    -qfRgnBuf(A6),scanBuf-qfStateA(A6)
        BRA.S     INITONE_DrawArc.BOK
INITONE_DrawArc.AOK:
        CMPI.W    #4,D5
        BNE.S     INITONE_DrawArc.BOK           ; not only the visible region
        MOVE.L    -qfRgnBuf(A6),scanBuf-qfStateB(A6)
INITONE_DrawArc.BOK:
        MOVE.W    -qfDstShift(A6),-(SP)
        JSR       ([$1A34.W,ZA0,ZA0.W])         ; trap $AB0D: GETSEEK puts the routine for the mask into qfSeekMask
SKIPSETUP_DrawArc:
        ; Calculate the address of the first row to draw. D2 = qfBufLeft.
        MOVE.W    -qaMinRect(A6),D1
        SUB.W     bounds-qfDstPix(A6),D1
        MOVE.W    rowBytes-qfDstPix(A6),D0
        ANDI.W    #$1FFF,D0                     ; without the flag bits of a PixMap
        MULU.W    D0,D1
        ADD.L     -qfDstPix(A6),D1
        SUB.W     bounds+left-qfDstPix(A6),D2
        MOVE.W    -qfDstShift(A6),D7
        LSL.W     D7,D2                         ; pixels to bits
        LSR.W     #3,D2                         ; bits to bytes
        EXT.L     D2
        ADD.L     D2,D1
        MOVE.L    D1,-qaDstLeft(A6)
        ; From here on, all horizontal coordinates count from the start of the mask. Only the
        ; integer words of the Fixed numbers change.
        MOVE.W    -qfBufLeft(A6),D1
        SUB.W     D1,left-qaMinRect(A6)
        SUB.W     D1,right-qaMinRect(A6)
        SUB.W     D1,LEFTMOSTEDGE-qaOuter(A6)
        SUB.W     D1,RIGHTMOSTEDGE-qaOuter(A6)
        SUB.W     D1,LEFTMOSTEDGE-qaInner(A6)
        SUB.W     D1,RIGHTMOSTEDGE-qaInner(A6)
        SUB.W     D1,-qaLine1(A6)
        SUB.W     D1,-qaLine2(A6)
        ; Get the loop for the mode.
        MOVE.W    -qfLocMode(A6),D2
        TST.B     -qaFast(A6)
        BEQ.S     INITONE_DrawArc.general
        JSR       ([$1A30.W,ZA0,ZA0.W])         ; trap $AB0C: FastSlabMode, A4 = the loop: black, invert or white
        MOVE.L    A4,-qaModeCase(A6)
        BRA.S     INITONE_DrawArc.GOFORIT
INITONE_DrawArc.general:
        MOVEQ     #0,D7
        MOVE.W    -qfLocMode(A6),D2
        BCLR      #2,D2                         ; bit 2: the inverse of the pattern. Fault: no test for an arithmetic mode
        BEQ.S     INITONE_DrawArc.NOTINV
        NOT.L     D7                            ; -1: PatExpand inverts the pattern
INITONE_DrawArc.NOTINV:
        JSR       ([$1A54.W,ZA0,ZA0.W])         ; trap $AB15: PatExpand makes a pattern with the depth of the destination. A fault: it can move the regions, but the state records have their addresses
        MOVE.W    -qfPatRow(A6),D1
        BNE.S     INITONE_DrawArc.DONEW         ; a large pattern
        ; A small pattern has 16 rows of 4 bytes.
        MOVEQ     #$F,D0                        ; the mask for the row number
        MOVEQ     #4,D1
        MOVE.W    D1,-qfPatRow(A6)
        MOVE.W    #3,-qfPatHMask(A6)
        MOVE.W    #$3F,-qfPatVMask(A6)
        BRA.S     INITONE_DrawArc.DOOLD
INITONE_DrawArc.DONEW:
        MOVEQ     #0,D0                         ; the size of the large pattern - 1
        MOVE.W    -qfPatVMask(A6),D0
        ADDQ.W    #1,D0
        DIVU.W    -qfPatRow(A6),D0              ; size / bytes in a row = the rows
        SUBQ.W    #1,D0                         ; the mask for the row number
INITONE_DrawArc.DOOLD:
        AND.W     -qaMinRect(A6),D0             ; the row of the pattern for the top of qaMinRect
        MULU.W    D1,D0
        MOVE.W    D0,-qfPatVPos(A6)             ; its offset in bytes
        MOVE.W    -qfLocMode(A6),D2
        JSR       ([$1A94.W,ZA0,ZA0.W])         ; trap $AB25: SlabMode, A4 = the loop for the mode
        MOVE.L    A4,-qaModeCase(A6)
        ; The loop for the rows. It starts at the top of the oval, also if the first rows are above
        ; qaMinRect. BumpOval calculates each edge from the edge of the row before it.
INITONE_DrawArc.GOFORIT:
        MOVE.W    -qaOuter(A6),D7               ; D7 = row
        MOVE.W    D7,-qfVert(A6)
NEXTROW_DrawArc:
        CMP.W     -qaSkipTop(A6),D7
        BLT.S     INITONE_DrawArc.YESBUMP       ; in the top corners
        CMP.W     -qaSkipBot(A6),D7
        BLT.S     INITONE_DrawArc.NOBUMP        ; straight sides: no change
INITONE_DrawArc.YESBUMP:
        MOVE.W    D7,-(SP)                      ; BumpOval changes D7
        MOVE.W    D7,D0
        LEA       -qaOuter(A6),A3
        JSR       BumpOval(PC)
        MOVE.W    (SP),D0
        LEA       -qaInner(A6),A3
        JSR       BumpOval(PC)                  ; no effect on a row without a hole
        MOVE.W    (SP)+,D7
        ; At the center, the arc goes from the top part into the bottom part. Change the sign of the
        ; flags: if line1 was a limit, it is not a limit from here on, and the opposite. The same is
        ; true for line2. A flag of 0 does not change: that line is horizontal and is not a limit.
INITONE_DrawArc.NOBUMP:
        CMP.W     -qaMidV(A6),D7
        BNE.S     INITONE_DrawArc.NOTMID        ; not the center
        TST.B     -qaArcFlag(A6)
        BEQ.S     INITONE_DrawArc.NOTMID        ; no arc
        NEG.W     -qaFlag1(A6)
        NEG.W     -qaFlag2(A6)
        CLR.B     -qaSkipFlag(A6)               ; do not ignore the bottom part
        MOVE.W    daArcAngle(A6),D0
        CMPI.W    #180,D0
        BGT.S     INITONE_DrawArc.OBTUSE1       ; more than 180: the arc is in the two parts
        BLT.S     INITONE_DrawArc.ACUTE1
        CMPI.W    #270,daStart(A6)
        BNE.S     INITONE_DrawArc.OBTUSE1
        BRA.W     DONE_DrawArc                  ; 180 degrees from 270: only the top part
INITONE_DrawArc.ACUTE1:
        MOVE.W    -qaFlag1(A6),D0               ; less than 180 degrees
        OR.W      -qaFlag2(A6),D0
        BPL.W     DONE_DrawArc                  ; not in the bottom part: the arc is complete
        ; A clockwise arc goes to the right in the top part and to the left in the bottom part. Thus
        ; line1 is the left limit above the center and the right limit below it. Interchange line1
        ; and line2, and then line1 is always the left limit.
INITONE_DrawArc.OBTUSE1:
        MOVE.W    -qaFlag1(A6),D0
        MOVE.W    -qaFlag2(A6),-qaFlag1(A6)
        MOVE.W    D0,-qaFlag2(A6)
        MOVE.L    -qaLine1(A6),D0
        MOVE.L    -qaLine2(A6),-qaLine1(A6)
        MOVE.L    D0,-qaLine2(A6)
        MOVE.L    -qaSlope1(A6),D0
        MOVE.L    -qaSlope2(A6),-qaSlope1(A6)
        MOVE.L    D0,-qaSlope2(A6)
INITONE_DrawArc.NOTMID:
        CMP.W     -qaMinRect(A6),D7
        BLT.W     NODRAW_DrawArc                ; above the rectangle: calculate, but do not draw
        TST.B     -qaSkipFlag(A6)
        BNE.W     NEXTPAT_DrawArc               ; the arc is not in this part
        TST.B     -qaFast(A6)
        BNE.S     INITONE_DrawArc.NOMASK        ; no mask
        JSR       ([-qfSeekMask.W,A6,ZA0.W])    ; get the mask for this row
INITONE_DrawArc.NOMASK:
        TST.B     -qaArcFlag(A6)
        BNE.S     INITONE_DrawArc.DOARC         ; an arc
        CMP.W     -qaInner(A6),D7
        BLT.W     SOVAL_DrawArc                 ; above the hole: solid
        CMP.W     OVALBOT-qaInner(A6),D7
        BGE.W     SOVAL_DrawArc                 ; below the hole: solid
        BRA.W     HOVAL_DrawArc
        ; An arc. The left limit on this row is the left edge of the oval, or line1 if it is more to
        ; the right. The right limit is the right edge, or line2 if it is more to the left.
INITONE_DrawArc.DOARC:
        MOVE.W    LEFTMOSTEDGE-qaOuter(A6),D1
        TST.W     -qaFlag1(A6)
        BPL.S     INITONE_DrawArc.left          ; line1 is not in this part
        CMP.W     -qaLine1(A6),D1
        BGE.S     INITONE_DrawArc.left
        MOVE.W    -qaLine1(A6),D1               ; the maximum
INITONE_DrawArc.left:
        MOVE.W    D1,-qaOuterLeft(A6)
        MOVE.W    RIGHTMOSTEDGE-qaOuter(A6),D2
        TST.W     -qaFlag2(A6)
        BPL.S     INITONE_DrawArc.right         ; line2 is not in this part
        CMP.W     -qaLine2(A6),D2
        BLE.S     INITONE_DrawArc.right
        MOVE.W    -qaLine2(A6),D2               ; the minimum
INITONE_DrawArc.right:
        MOVE.W    D2,-qaOuterRight(A6)
        CMP.W     -qaInner(A6),D7
        BLT.W     SARC_DrawArc                  ; no hole on this row
        CMP.W     OVALBOT-qaInner(A6),D7
        BGE.W     SARC_DrawArc
        ; With a hole: the left part of the ring ends at the hole or at line2. The right part starts
        ; at the hole or at line1.
        MOVE.W    LEFTMOSTEDGE-qaInner(A6),D0
        TST.W     -qaFlag2(A6)
        BPL.S     INITONE_DrawArc.innerLeft
        CMP.W     -qaLine2(A6),D0
        BLE.S     INITONE_DrawArc.innerLeft
        MOVE.W    -qaLine2(A6),D0
INITONE_DrawArc.innerLeft:
        MOVE.W    D0,-qaInnerLeft(A6)
        MOVE.W    RIGHTMOSTEDGE-qaInner(A6),D0
        TST.W     -qaFlag1(A6)
        BPL.S     INITONE_DrawArc.innerRight
        CMP.W     -qaLine1(A6),D0
        BGE.S     INITONE_DrawArc.innerRight
        MOVE.W    -qaLine1(A6),D0
INITONE_DrawArc.innerRight:
        MOVE.W    D0,-qaInnerRight(A6)
        CMP.W     D2,D1
        BGE.S     INITONE_DrawArc.gap           ; the left limit is not to the left of the right limit
        MOVE.W    -qaInnerLeft(A6),D2
        BSR.S     ONESLAB                       ; left part of the ring
        MOVE.W    -qaInnerRight(A6),D1
        MOVE.W    -qaOuterRight(A6),D2
        BRA.W     DOSLAB_DrawArc                ; right part of the ring
        ; The left limit is not to the left of the right limit. If the arc is larger than 180
        ; degrees and has line1 and
        ; line2 in this part, the space between them is not in the arc. The 2 sides of that space
        ; are in it. In all other conditions the row is empty.
INITONE_DrawArc.gap:
        MOVE.W    -qaFlag1(A6),D0
        AND.W     -qaFlag2(A6),D0
        BPL.W     NEXTPAT_DrawArc               ; one of them is not in this part
        CMPI.W    #180,daArcAngle(A6)
        BLE.W     NEXTPAT_DrawArc               ; a small arc: empty
        ; The space can be fully in the left or in the right part of the ring. Then it cuts this
        ; part into 2 pieces, and the row has 3 pieces.
        CMP.W     -qaInnerLeft(A6),D2
        BNE.S     INITONE_DrawArc.notleft       ; line2 is not in the left part
        MOVE.W    LEFTMOSTEDGE-qaInner(A6),D2   ; from line1 to the hole
        BRA.S     INITONE_DrawArc.third
INITONE_DrawArc.notleft:
        MOVE.W    -qaOuterLeft(A6),D0
        CMP.W     -qaInnerRight(A6),D0
        BNE.S     INITONE_DrawArc.NOT3          ; line1 is not in the right part: 2 pieces
        MOVE.W    RIGHTMOSTEDGE-qaInner(A6),D1  ; from the hole to line2
        MOVE.W    -qaOuterRight(A6),D2
INITONE_DrawArc.third:
        BSR.S     ONESLAB
INITONE_DrawArc.NOT3:
        MOVE.W    LEFTMOSTEDGE-qaOuter(A6),D1   ; the left part, up to line2 or the hole
        MOVE.W    -qaInnerLeft(A6),D2
        BSR.S     ONESLAB
        MOVE.W    -qaInnerRight(A6),D1          ; the right part, from line1 or the hole
        MOVE.W    RIGHTMOSTEDGE-qaOuter(A6),D2
        BRA.S     DOSLAB_DrawArc

;---------------------------------------------------------------------------------------------------
; ONESLAB                                                                                   $021CAA
;
; Draws one horizontal piece of the shape. A local routine of DrawArc. It loads the registers for
; DrawSlab. DrawSlab does not draw if the left end is not less than the right end.
;
; The end of the row loop and the exit of DrawArc come after it.
;
; In:    D1.W  left end, counted from qfBufLeft
;        D2.W  right end
;        A6.L  frame of DrawArc
; Out:   none
; Uses:  D0-D6, A0-A4
; Name:  Apple, DrawArc.a:875
; Apple: QuickDraw/DrawArc.a:875-886
;---------------------------------------------------------------------------------------------------
ONESLAB:
        MOVE.W    -qfPatVPos(A6),D6
        LEA       ([-qfExPat.W,A6],D6.W),A0     ; A0 = this row of the pattern
        MOVE.L    (A0),D6                       ; 32 bits of a small pattern
        MOVEA.L   -qaDstLeft(A6),A1
        MOVEA.L   -qfRgnBuf(A6),A2
        LEA       -qaMinRect(A6),A3             ; the left and right limits
        MOVEA.L   -qaModeCase(A6),A4
        MOVE.W    -qfDstShift(A6),D0
        MOVE.L    -qfFColor(A6),D4
        MOVE.L    -qfBColor(A6),D5
        JSR       ([$1A2C.W,ZA0,ZA0.W])         ; trap $AB0B: DrawSlab
        RTS
SARC_DrawArc:
        ; DrawArc comes here for a row of an arc without a hole. D1 = qaOuterLeft, D2 =
        ; qaOuterRight.
        CMP.W     D2,D1
        BLT.S     DOSLAB_DrawArc                ; one piece
        ; The left limit is not to the left of the right limit, as at .gap above: draw the 2 sides,
        ; or no pixel.
        MOVE.W    -qaFlag1(A6),D0
        AND.W     -qaFlag2(A6),D0
        BPL.S     NEXTPAT_DrawArc               ; one of them is not in this part
        CMPI.W    #180,daArcAngle(A6)
        BLE.S     NEXTPAT_DrawArc               ; a small arc: empty
        MOVE.W    LEFTMOSTEDGE-qaOuter(A6),D1   ; from the left edge to line2
        BSR.S     ONESLAB
        MOVE.W    -qaOuterLeft(A6),D1           ; from line1 to the right edge
        MOVE.W    RIGHTMOSTEDGE-qaOuter(A6),D2
        BRA.S     DOSLAB_DrawArc
HOVAL_DrawArc:
        ; A row of the outline of an oval: the left and the right part of the ring.
        MOVE.W    LEFTMOSTEDGE-qaOuter(A6),D1
        MOVE.W    LEFTMOSTEDGE-qaInner(A6),D2
        BSR.S     ONESLAB
        MOVE.W    RIGHTMOSTEDGE-qaInner(A6),D1
        MOVE.W    RIGHTMOSTEDGE-qaOuter(A6),D2
        BSR.S     ONESLAB
        BRA.S     NEXTPAT_DrawArc
SOVAL_DrawArc:
        ; A row of an oval without a hole.
        MOVE.W    LEFTMOSTEDGE-qaOuter(A6),D1
        MOVE.W    RIGHTMOSTEDGE-qaOuter(A6),D2
DOSLAB_DrawArc:
        BSR.S     ONESLAB                       ; the last piece of this row
NEXTPAT_DrawArc:
        ; Go to the next row of the pattern and of the bitmap.
        MOVE.W    -qfPatVPos(A6),D0
        ADD.W     -qfPatRow(A6),D0
        AND.W     -qfPatVMask(A6),D0            ; after the last row, the pattern starts again
        MOVE.W    D0,-qfPatVPos(A6)
        MOVE.W    rowBytes-qfDstPix(A6),D0
        ANDI.W    #$1FFF,D0                     ; without the flag bits of a PixMap
        EXT.L     D0
        ADD.L     D0,-qaDstLeft(A6)
NODRAW_DrawArc:
        ; Rows above qaMinRect come here directly. line1 and line2 must move on each row.
        MOVE.L    -qaSlope1(A6),D0
        ADD.L     D0,-qaLine1(A6)
        MOVE.L    -qaSlope2(A6),D0
        ADD.L     D0,-qaLine2(A6)
        ADDQ.W    #1,D7
        MOVE.W    D7,-qfVert(A6)                ; the row for the mask routine
        CMP.W     bottom-qaMinRect(A6),D7
        BLT.W     NEXTROW_DrawArc               ; more rows
DONE_DrawArc:
        TST.B     -qaOnScreen(A6)
        BEQ.S     GOHOME_DrawArc                ; no call of ShieldCursor before
        JSR       ([$F4C.W,ZA0,ZA0.W])          ; _ShowCursor
GOHOME_DrawArc:
        ; DrawArc comes directly here when no pixel can change. Then it did not call ShieldCursor.
        BSET      #hiliteBit,HiliteMode         ; a highlight is for one operation only
        MOVEA.L   -qaSaveSP(A6),SP              ; release the mask and the region buffers
        MOVEM.L   (SP)+,D0-D7/A1-A4
        UNLK      A6
        RTD       #$14
