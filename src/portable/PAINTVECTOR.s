; PAINTVECTOR.s
; Fills a polygon, one row after the other, without a region
; $022DF8-$0232F2
;
; The start of SORTVECTORS.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PAINTVECTOR                                                                               $022DF8
;
; Fills a polygon, one row after the other, without a region. The polygon is a sorted list of its
; lines from SORTVECTORS, without the horizontal ones.
;
; An edge record is a line on the current row: its horizontal position, its slope, and the row of
; its end. The active list has the edges of the current row from left to right. For each row, the
; routine:
;
;     1. makes an edge for each line that starts on the row, and puts it into the list
;     2. makes the mask of the clip regions for the row (SEEKMASK_PaintVector)
;     3. goes through the list and draws from each edge that goes in to the edge that goes out
;     4. moves each edge by its slope to the next row, and removes edges at their end
;
; If an edge crosses the one to its left, step 4 puts it at its new position in the list. The edge
; records are on the stack. If there is no more space, the routine stops, and the last part of the
; polygon is not there.
;
; The first part, up to SKIPSETUP_PaintVector, is a copy of the set-up of DrawArc.
;
; PROCEDURE PaintVector(vectors: Ptr; count: INTEGER; eoFill: BOOLEAN; box: Rect; mode: INTEGER;
; pat:
;        Pattern)
;
; In:    18(SP).L  address of the list of lines
;        16(SP).W  number of lines
;        14(SP).B  not 0 = even-odd rule, 0 = winding number. DrawPoly gives $FF
;        10(SP).L  address of the rectangle around the polygon
;        8(SP).W   mode: 8 to 15. For other modes the routine draws nothing
;        4(SP).L   address of the pattern
;        (A5).L    address of the QuickDraw globals
; Out:   none
; Uses:  A0
; Map:   PAINTVECTOR
; Apple: QuickDraw/Classic/Polygons.m.a:553-1156
;---------------------------------------------------------------------------------------------------
PAINTVECTOR:
        LINK.W    A6,#-pvActive
        MOVEM.L   D0-D7/A1-A5,-(SP)
        MOVE.L    SP,-daSaveStk(A6)
        MOVE.L    A5,-daSaveA5(A6)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A3                       ; thePort
        TST.W     pnVis(A3)
        BLT.W     GoHome_PaintVector            ; the pen is hidden
        MOVE.L    A3,-daPort(A6)
        MOVEQ     #-8,D0
        AND.W     pvMode(A6),D0
        CMPI.W    #patCopy,D0                   ; only pattern modes, 8 to 15
        BNE.W     GoHome_PaintVector
        ; A negative colrBit stops the color separation. Then ColorMap does not change the mode or
        ; the pattern, and the call is not necessary.
        TST.W     colrBit(A3)
        BMI.S     PAINTVECTOR.NOCOLOR
        MOVE.W    pvMode(A6),-(SP)
        MOVE.L    pvPat(A6),-(SP)
        JSR       ColorMap(PC)                  ; changes the mode and the pattern for the colors of the port
        MOVE.L    (SP)+,pvPat(A6)
        MOVE.W    (SP)+,pvMode(A6)
        ; From here on, A5 is the port and not the globals, but not during ShieldCursor,
        ; PatExpand and ShowCursor. A2 = clipRgn, A3 = visRgn.
PAINTVECTOR.NOCOLOR:
        MOVEA.L   A3,A5
        MOVEA.L   clipRgn(A5),A2
        MOVEA.L   (A2),A2
        MOVEA.L   visRgn(A5),A3
        MOVEA.L   (A3),A3
        MOVE.L    pvRect(A6),-(SP)
        PEA       portBounds(A5)
        PEA       rgnBBox(A2)
        PEA       rgnBBox(A3)
        MOVE.W    #4,-(SP)                      ; 4 rectangles
        PEA       -daMinRect(A6)
        JSR       RSect(PC)                     ; their intersection
        BEQ.W     GoHome_PaintVector            ; no pixel to draw
        ; Is the fast procedure possible? It uses no mask and no pattern. The conditions: only a
        ; rectangle clips, and the pattern is black or white.
        CLR.B     -daFastFlag(A6)
        CMPI.W    #rgnData,(A2)                 ; a region of 10 bytes is a rectangle
        BNE.S     PAINTVECTOR.FLAGOK            ; clipRgn is not
        CMPI.W    #rgnData,(A3)
        BEQ.S     PAINTVECTOR.CKPAT             ; the 2 regions are rectangles
        MOVE.L    visRgn(A5),-(SP)
        PEA       -daMinRect(A6)
        JSR       TrimRect(PC)                  ; is the part of visRgn in daMinRect a rectangle?
        BLT.W     GoHome_PaintVector            ; that part is empty
        BGT.S     PAINTVECTOR.FLAGOK            ; no rectangle
PAINTVECTOR.CKPAT:
        MOVEA.L   pvPat(A6),A0
        MOVE.L    (A0)+,D0
        CMP.L     (A0)+,D0                      ; are the 2 long words the same?
        BNE.S     PAINTVECTOR.FLAGOK
        NOT.L     D0
        BEQ.S     PAINTVECTOR.YESFLAG           ; all ones: black
        NOT.L     D0
        BNE.S     PAINTVECTOR.FLAGOK            ; not all zeros: not white
        EORI.W    #4,pvMode(A6)                 ; white in one mode is black in the mode with the inverted pattern
PAINTVECTOR.YESFLAG:
        ST        -daFastFlag(A6)
        MOVEQ     #7,D0
        AND.W     pvMode(A6),D0
        MOVE.B    PAINTVECTOR.MODEMAP(PC,D0.W),D0
        BMI.W     GoHome_PaintVector            ; this mode does not change a pixel
        MOVE.W    D0,pvMode(A6)                 ; 0 = black, 1 = invert, 2 = white
        BRA.S     PAINTVECTOR.FLAGOK
PAINTVECTOR.MODEMAP:
        DC.B      0                             ; patCopy with black: black
        DC.B      0                             ; patOr with black: black
        DC.B      1                             ; patXor with black: invert
        DC.B      2                             ; patBic with black: white
        DC.B      2                             ; notPatCopy with black: white
        DC.B      $FF,$FF,$FF                   ; notPatOr, notPatXor, notPatBic with black: no change
        ; Hide the cursor if it is in the rectangle.
PAINTVECTOR.FLAGOK:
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
        BNE.W     SKIPSETUP_PaintVector         ; the fast procedure has no mask
        MOVE.W    -daMinRect+right(A6),D0
        SUB.W     D2,D0
        LSR.W     #5,D0                         ; 32 pixels for each long word
        MOVE.W    D0,-daBufSize(A6)
PAINTVECTOR.CLRMASK:
        CLR.L     -(SP)                         ; the mask is on the stack, all zeros
        DBF       D0,PAINTVECTOR.CLRMASK
        MOVE.L    SP,-daMaskBuf(A6)
        ; Prepare each region that is not a rectangle. A rectangle gets a state that is correct for
        ; all rows.
        CLR.W     D5                            ; no such region
        MOVE.W    #-32767,-daStateA+thisV(A6)
        MOVE.W    #32767,-daStateA+nextV(A6)
        CMPI.W    #rgnData,(A2)
        BEQ.S     PAINTVECTOR.ARECT             ; clipRgn is a rectangle
        ADDQ.W    #2,D5
        MOVEA.L   A2,A0
        LEA       -daStateA(A6),A1
        BSR.S     INITONE_PaintVector           ; prepares the state record of clipRgn
PAINTVECTOR.ARECT:
        MOVE.W    #-32767,-daStateB+thisV(A6)   ; visRgn
        MOVE.W    #32767,-daStateB+nextV(A6)
        CMPI.W    #rgnData,(A3)
        BEQ.S     BRECT_PaintVector             ; visRgn is a rectangle
        ADDQ.W    #4,D5
        MOVEA.L   A3,A0
        LEA       -daStateB(A6),A1
        PEA       BRECT_PaintVector(PC)         ; the return address: INITONE_PaintVector comes here for visRgn, without a BSR

;---------------------------------------------------------------------------------------------------
; INITONE_PaintVector                                                                       $022F4A
;
; Prepares the playback of one region that is not a rectangle. A local routine of PAINTVECTOR. For
; clipRgn, PAINTVECTOR calls it. For visRgn, it pushes the address BRECT_PaintVector and goes on
; into this routine.
;
; The code from BRECT_PaintVector on is the last part of PAINTVECTOR: the remaining set-up, and the
; loop for all rows. It uses A3 = the next line of the list, D3 = number of lines that remain, and
; D7 = the current row.
;
; In:    A0.L  the region (not its handle)
;        A1.L  its state record in the frame
;        A6.L  frame of PAINTVECTOR
; Out:   SP    lower: the scan line buffer of the region stays on the stack
; Uses:  D0-D2, A0
; Name:  Apple, Polygons.m.a:763 (INITONE)
; Apple: QuickDraw/Classic/Polygons.m.a:763-1046
;---------------------------------------------------------------------------------------------------
INITONE_PaintVector:
        MOVE.W    -daMinRect+left(A6),D0
        MOVE.W    -daMinRect+right(A6),D1
        MOVE.W    -daBufLeft(A6),D2             ; the code after SKIPSETUP_PaintVector uses D2
        JMP       InitRgn(PC)                   ; it allocates the buffer and returns to PAINTVECTOR
BRECT_PaintVector:
        ; If the 2 regions are rectangles, the mask is the same for all rows: ones from the left to
        ; the right of daMinRect.
        MOVE.W    D5,-daRectFlag(A6)
        BNE.S     SKIPSETUP_PaintVector
        MOVEA.L   -daMaskBuf(A6),A0
        MOVE.W    -daMinRect+left(A6),D3
        SUB.W     -daBufLeft(A6),D3
        MOVE.W    -daMinRect+right(A6),D4
        SUB.W     -daBufLeft(A6),D4
        JSR       XorSlab(PC)
SKIPSETUP_PaintVector:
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
        ; From here on, daMinRect counts from the start of the mask. The h of a line is local until
        ; the loop makes its edge record.
        MOVE.W    -daBufLeft(A6),D1
        SUB.W     D1,-daMinRect+left(A6)
        SUB.W     D1,-daMinRect+right(A6)
        MOVE.W    pvMode(A6),D2
        TST.B     -daFastFlag(A6)
        BEQ.S     INITONE_PaintVector.withMask  ; the usual procedure, with mask and pattern
        JSR       FastSlabMode(PC)              ; A4 = the loop for black, invert or white
        MOVE.L    A4,-daModeCase(A6)
        CLR.W     -pvPatIndex(A6)               ; there is no pattern. The number must be even
        BRA.S     INITONE_PaintVector.GoForIt
INITONE_PaintVector.withMask:
        JSR       SlabMode(PC)                  ; A4 = the loop for the mode
        MOVE.L    A4,-daModeCase(A6)
        ; Make the pattern as 16 rows of 32 pixels. A mode of 12 to 15 inverts it.
        MOVEQ     #0,D7
        MOVE.W    pvMode(A6),D2
        BCLR      #2,D2
        BEQ.S     INITONE_PaintVector.NOTINV    ; 8 to 11
        NOT.L     D7
INITONE_PaintVector.NOTINV:
        MOVE.W    portBounds+left(A5),D2        ; with patAlign = 0, the pattern has its origin at the local point (0,0)
        MOVEA.L   pvPat(A6),A0
        LEA       -daExPat(A6),A1
        MOVEA.L   -daSaveA5(A6),A5              ; the globals
        JSR       PatExpand(PC)
        MOVEA.L   -daPort(A6),A5
        MOVEQ     #$F,D0
        AND.W     -daMinRect+top(A6),D0         ; the row of the pattern for the first row to draw
        LSL.W     #2,D0                         ; 4 bytes for each row
        MOVE.W    D0,-pvPatIndex(A6)
        ; The lists are empty. The edge records can fill the stack down to 256 bytes above its
        ; limit.
INITONE_PaintVector.GoForIt:
        CLR.L     -pvFreeList(A6)
        CLR.L     -pvActive(A6)
        _StackSpace                             ; D0 = free bytes of the stack
        MOVE.L    SP,D1
        SUB.L     D0,D1
        ADDI.L    #$100,D1
        MOVE.L    D1,-pvStackLimit(A6)
        MOVEA.L   pvVectors(A6),A3
        MOVE.W    (A3),D7                       ; D7 = the row of the first line
        MOVE.W    pvCount(A6),D3
ActiveLoop_PaintVector:
        ; The loop for the rows. Step 1: make a sorted list of the lines that start on this row. A0
        ; = its first edge, A1 = its last edge.
        SUBA.L    A0,A0
        SUBA.L    A1,A1
        TST.W     D3
        BEQ.W     INITONE_PaintVector.NoNewEdges ; no more lines
INITONE_PaintVector.NewEdgeLoop:
        CMP.W     (A3),D7                       ; v of the line
        BNE.W     INITONE_PaintVector.NoNewEdges ; it starts below this row
        MOVEA.L   -pvFreeList(A6),A2            ; is there a record without use?
        MOVE.L    A2,D0
        BNE.S     INITONE_PaintVector.FreeAndEasy
        SUBA.W    #edgeSize,SP                  ; no: make one on the stack
        MOVEA.L   SP,A2
        CMPA.L    -pvStackLimit(A6),A2
        BGE.S     INITONE_PaintVector.StackEdge
        BRA.W     NoMorePoly_PaintVector        ; no more space: stop here
INITONE_PaintVector.FreeAndEasy:
        MOVE.L    (A2),-pvFreeList(A6)
        ; The slope is width / height. The next instructions put the edge on the same pixels as a
        ; line of PutLine, which made the polygons of the older ROMs.
INITONE_PaintVector.StackEdge:
        MOVEM.L   A0-A1,-(SP)
        CLR.L     -(SP)                         ; space for the result
        MOVE.L    vecDelta(A3),-(SP)            ; the height at (SP), the width at 2(SP)
        _FixRatio                               ; D2 = width / height, Fixed
        MOVE.L    (SP)+,D2
        MOVEM.L   (SP)+,A0-A1
        MOVE.W    h(A3),D1
        SUB.W     -daBufLeft(A6),D1             ; from the start of the mask
        SWAP      D1
        MOVE.W    #-$8000,D1                    ; + 1/2 pixel
        MOVE.L    D2,D0
        ASR.L     #1,D0
        ADD.L     D0,D1                         ; + half of the slope: the middle of the row
        MOVE.L    #$10000,D0                    ; 1.0
        TST.L     D2
        BMI.S     INITONE_PaintVector.NegSlope
        CMP.L     D0,D2
        BGE.S     INITONE_PaintVector.SlopeOkay ; 1 or more to the right for each row
        ADD.L     D2,D1                         ; less than 1: + the slope
        BRA.S     INITONE_PaintVector.SlopeOkay
INITONE_PaintVector.NegSlope:
        CMPI.L    #-$10000,D2
        BGE.S     INITONE_PaintVector.SlopeOkay ; 1 or less to the left for each row
        ADD.L     D0,D1                         ; more than 1 to the left: + 1
INITONE_PaintVector.SlopeOkay:
        MOVE.L    D1,edgeX(A2)
        MOVE.L    D2,edgeSlope(A2)
        MOVEQ     #1,D1                         ; D1 = 1: the line goes down
        MOVE.W    vecDelta(A3),D0
        BPL.S     INITONE_PaintVector.SignOkay
        NEG.W     D0                            ; it goes up
        NEG.W     D1
INITONE_PaintVector.SignOkay:
        ADD.W     D7,D0
        MOVE.W    D0,edgeLastV(A2)
        TST.B     pvEoFill(A6)
        BEQ.S     INITONE_PaintVector.Winder
        MOVEQ     #0,D1                         ; the even-odd rule does not use the direction
INITONE_PaintVector.Winder:
        MOVE.W    D1,edgeSign(A2)
        MOVE.L    A0,D0                         ; is the new list empty?
        BNE.S     INITONE_PaintVector.InsertMid
        MOVEA.L   A2,A0
        MOVEA.L   A2,A1                         ; the edge is the first and the last one
        CLR.L     (A2)
        CLR.L     edgePrev(A2)
        BRA.S     INITONE_PaintVector.InsertDone
        ; Go back from the last edge to one that is not to the right of the new edge.
INITONE_PaintVector.InsertMid:
        MOVEA.L   A1,A4
        MOVE.L    edgeX(A2),D0
INITONE_PaintVector.InsertNext:
        CMP.L     edgeX(A4),D0
        BGE.S     INITONE_PaintVector.InsertIt  ; put it after this one
        MOVEA.L   edgePrev(A4),A4
        MOVE.L    A4,D1
        BNE.S     INITONE_PaintVector.InsertNext
        MOVE.L    A0,(A2)                       ; it becomes the first edge
        MOVE.L    A2,edgePrev(A0)
        CLR.L     edgePrev(A2)
        MOVEA.L   A2,A0
        BRA.S     INITONE_PaintVector.InsertDone
INITONE_PaintVector.InsertIt:
        CMPA.L    A1,A4
        BEQ.S     INITONE_PaintVector.InsertEnd
        MOVE.L    A4,edgePrev(A2)               ; between A4 and the next one
        MOVE.L    (A4),D0
        MOVE.L    A2,(A4)
        MOVE.L    D0,(A2)
        MOVEA.L   D0,A4
        MOVE.L    A2,edgePrev(A4)
        BRA.S     INITONE_PaintVector.InsertDone
INITONE_PaintVector.InsertEnd:
        MOVE.L    A2,(A1)                       ; it becomes the last edge
        MOVE.L    A1,edgePrev(A2)
        CLR.L     (A2)
        MOVEA.L   A2,A1
INITONE_PaintVector.InsertDone:
        ADDQ.L    #vecSize,A3                   ; the next line
        SUBQ.W    #1,D3
        BGT.W     INITONE_PaintVector.NewEdgeLoop
        ; Merge the new edges with the active list. A0 = the next new edge, A4 = the next active
        ; one, A1 = the last edge of the result.
INITONE_PaintVector.NoNewEdges:
        SUBA.L    A1,A1
        MOVEA.L   -pvActive(A6),A4
INITONE_PaintVector.MergeLoop:
        MOVE.L    A4,D0
        BNE.S     INITONE_PaintVector.NextOrMerge
        MOVE.L    A0,D0
        BEQ.S     INITONE_PaintVector.merged    ; the 2 lists are at their end
        MOVE.L    A1,edgePrev(A0)               ; only new edges remain. The flags tell if A1 is 0
        BNE.S     INITONE_PaintVector.C1
        MOVE.L    A0,-pvActive(A6)
        BRA.S     INITONE_PaintVector.merged
INITONE_PaintVector.C1:
        MOVE.L    A0,(A1)                       ; put the new edges at the end
        BRA.S     INITONE_PaintVector.merged
INITONE_PaintVector.NextOrMerge:
        MOVE.L    A0,D0
        BNE.S     INITONE_PaintVector.MergeEdges
        MOVE.L    A1,edgePrev(A4)               ; only active edges remain
        BNE.S     INITONE_PaintVector.C2
        MOVE.L    A4,-pvActive(A6)
        BRA.S     INITONE_PaintVector.merged
INITONE_PaintVector.C2:
        MOVE.L    A4,(A1)                       ; put the active edges at the end
        BRA.S     INITONE_PaintVector.merged
INITONE_PaintVector.MergeEdges:
        MOVE.L    edgeX(A4),D0                  ; take the edge that is more to the left
        CMP.L     edgeX(A0),D0
        BLE.S     INITONE_PaintVector.C3
        MOVEA.L   A0,A2
        MOVEA.L   (A2),A0
        BRA.S     INITONE_PaintVector.C4
INITONE_PaintVector.C3:
        MOVEA.L   A4,A2                         ; use the active edge
        MOVEA.L   (A2),A4
INITONE_PaintVector.C4:
        MOVE.L    A1,edgePrev(A2)               ; put the edge at the end
        BNE.S     INITONE_PaintVector.C5
        MOVE.L    A2,-pvActive(A6)              ; the first edge of the result
        BRA.S     INITONE_PaintVector.C6
INITONE_PaintVector.C5:
        MOVE.L    A2,(A1)                       ; it follows the edge before
INITONE_PaintVector.C6:
        CLR.L     (A2)                          ; it is the last edge
        MOVEA.L   A2,A1
        BRA.S     INITONE_PaintVector.MergeLoop
        ; Step 2: the mask for this row. The rows above daMinRect only move the edges.
INITONE_PaintVector.merged:
        CMP.W     -daMinRect+top(A6),D7
        BLT.S     INITONE_PaintVector.noMask    ; above the first row to draw
        TST.B     -daFastFlag(A6)
        BNE.S     INITONE_PaintVector.noMask    ; no mask
        JSR       SEEKMASK_PaintVector(PC)
        ; Steps 3 and 4, for each edge of the active list. A1 = the edge, A4 = the next one. D5 = 0
        ; outside of the polygon. D6 = where the inner part starts.
INITONE_PaintVector.noMask:
        MOVEA.L   -pvActive(A6),A4
        MOVEQ     #0,D5
SlabLoop_PaintVector:
        MOVEA.L   A4,A1
        MOVEA.L   (A1),A4
        CMP.W     edgeLastV(A1),D7
        BGE.W     RemoveEdge_PaintVector        ; the edge is at its end
        MOVE.W    edgeSign(A1),D0
        BEQ.S     INITONE_PaintVector.DoToggle1 ; the even-odd rule
        TST.W     D5                            ; the winding number: outside until now?
        BNE.S     INITONE_PaintVector.NoWrapMove
        MOVE.W    edgeX(A1),D6                  ; yes: the inner part starts here
INITONE_PaintVector.NoWrapMove:
        ADD.W     D0,D5
        BNE.S     BumpX_PaintVector             ; not 0: still in the polygon
INITONE_PaintVector.NoLineMove:
        MOVE.W    edgeX(A1),D0                  ; the inner part ends here
        CMP.W     D6,D0
        BGT.S     DrawLine_PaintVector          ; it has pixels: draw it
        BRA.S     BumpX_PaintVector
INITONE_PaintVector.DoToggle1:
        EORI.W    #1,D5                         ; each edge changes between in and out
        BEQ.S     INITONE_PaintVector.NoLineMove
        MOVE.W    edgeX(A1),D6                  ; the inner part starts here
        BRA.S     BumpX_PaintVector

;---------------------------------------------------------------------------------------------------
; ONESLAB_PaintVector                                                                       $0231A8
;
; Draws one horizontal piece of the current row, with the pattern and the mask. A local routine of
; PAINTVECTOR. The code after it is the last part of the loop of PAINTVECTOR.
;
; In:    D1.W, D2.W  left and right end, from the start of the mask
;        A6.L  frame of PAINTVECTOR
; Out:   none
; Uses:  D0-D3, D6, A0-A4
; Name:  Apple, Polygons.m.a:1048 (ONESLAB)
; Apple: QuickDraw/Classic/Polygons.m.a:1048-1139
;---------------------------------------------------------------------------------------------------
ONESLAB_PaintVector:
        MOVEQ     #$3F,D6                       ; 16 rows of 4 bytes
        AND.W     -pvPatIndex(A6),D6
        MOVE.L    -daExPat(A6,D6.W),D6          ; D6 = the row of the pattern
        LEA       MASKTAB(PC),A0
        MOVEA.L   -daDstLeft(A6),A1
        MOVEA.L   -daMaskBuf(A6),A2
        LEA       -daMinRect(A6),A3
        MOVEA.L   -daModeCase(A6),A4
        JMP       DrawSlab(PC)                  ; it cuts the piece to daMinRect and returns to the caller
DrawLine_PaintVector:
        CMP.W     -daMinRect+top(A6),D7
        BLT.S     BumpX_PaintVector             ; above the first row to draw
        MOVE.W    D6,D1
        MOVE.W    D0,D2
        MOVEM.L   D3-D6/A1-A4,-(SP)
        BSR.S     ONESLAB_PaintVector
        MOVEM.L   (SP)+,D3-D6/A1-A4
BumpX_PaintVector:
        ; Move the edge to the next row. If it is then to the left of the edge before it, the 2
        ; lines cross: put it at its new position.
        MOVE.L    edgeX(A1),D0
        ADD.L     edgeSlope(A1),D0
        MOVE.L    D0,edgeX(A1)
        MOVEA.L   edgePrev(A1),A2
        MOVE.L    A2,D1
        BEQ.S     ONESLAB_PaintVector.CheckEdge ; the first edge
        CMP.L     edgeX(A2),D0
        BGE.S     ONESLAB_PaintVector.CheckEdge ; the order is correct
        MOVE.L    (A1),(A2)                     ; take the edge out of the list
        BEQ.S     ONESLAB_PaintVector.NextIsNil
        MOVEA.L   (A1),A0
        MOVE.L    A2,edgePrev(A0)
ONESLAB_PaintVector.NextIsNil:
        MOVEA.L   edgePrev(A2),A2
        MOVE.L    A2,D1
        BNE.S     ONESLAB_PaintVector.CheckCross
        MOVEA.L   -pvActive(A6),A2              ; it becomes the first edge
        MOVE.L    A2,(A1)
        CLR.L     edgePrev(A1)
        MOVE.L    A1,edgePrev(A2)
        MOVE.L    A1,-pvActive(A6)
        BRA.S     ONESLAB_PaintVector.CheckEdge
ONESLAB_PaintVector.CheckCross:
        CMP.L     edgeX(A2),D0
        BLT.S     ONESLAB_PaintVector.NextIsNil
        MOVEA.L   (A2),A0                       ; put it after A2
        MOVE.L    A0,(A1)
        MOVE.L    A2,edgePrev(A1)
        MOVE.L    A1,edgePrev(A0)
        MOVE.L    A1,(A2)
        BRA.S     ONESLAB_PaintVector.CheckEdge
RemoveEdge_PaintVector:
        ; The edge is at its end. Take it out of the active list and keep its record for a new edge.
        MOVEA.L   edgePrev(A1),A0
        MOVE.L    A0,D0
        BNE.S     ONESLAB_PaintVector.PrevNotNil
        MOVE.L    (A1),-pvActive(A6)
        BRA.S     ONESLAB_PaintVector.PrevWasNil
ONESLAB_PaintVector.PrevNotNil:
        MOVE.L    (A1),(A0)
ONESLAB_PaintVector.PrevWasNil:
        BEQ.S     ONESLAB_PaintVector.NextWasNil ; the flags are those of the MOVE: there is no next edge
        MOVEA.L   (A1),A2
        MOVE.L    A0,edgePrev(A2)
ONESLAB_PaintVector.NextWasNil:
        MOVE.L    -pvFreeList(A6),(A1)
        MOVE.L    A1,-pvFreeList(A6)
        MOVEA.L   A0,A1
ONESLAB_PaintVector.CheckEdge:
        MOVE.L    A4,D0
        BNE.W     SlabLoop_PaintVector          ; one more edge on this row
        ; Go to the next row.
        CMP.W     -daMinRect+top(A6),D7
        BLT.S     ONESLAB_PaintVector.BumpY     ; above the first row to draw
        ADDQ.W    #4,-pvPatIndex(A6)            ; the next row of the pattern
        MOVE.W    portBits+rowBytes(A5),D0
        EXT.L     D0
        ADD.L     D0,-daDstLeft(A6)             ; the next row of the bitmap
ONESLAB_PaintVector.BumpY:
        ADDQ.W    #1,D7
        CMP.W     -daMinRect+bottom(A6),D7
        BGE.S     NoMorePoly_PaintVector        ; the last row is done
        TST.L     -pvActive(A6)
        BNE.W     ActiveLoop_PaintVector        ; there are edges
        TST.W     D3
        BNE.W     ActiveLoop_PaintVector        ; there are more lines
NoMorePoly_PaintVector:
        _ShowCursor                             ; shows the cursor again, after ShieldCursor
GoHome_PaintVector:
        MOVEA.L   -daSaveStk(A6),SP             ; removes the buffers and the edge records
        MOVEM.L   (SP)+,D0-D7/A1-A5
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$12,SP                       ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SEEKMASK_PaintVector                                                                      $02329A
;
; Makes the mask for the current row: the intersection of clipRgn and visRgn, as far as they are not
; rectangles. A local routine of PAINTVECTOR. The same routine of RgnBlt is faster. For 2 regions,
; this one makes the mask again on each row, also if no region changed.
;
; In:    D7.W  the row
;        A6.L  frame of PAINTVECTOR, with daRectFlag and the state records
; Out:   daMaskBuf  address of the mask, which holds the bits for the row
; Uses:  D0, D1, A0-A2
; Name:  Apple, Polygons.m.a:1149 (SEEKMASK)
; Apple: QuickDraw/Classic/Polygons.m.a:1149-1190
;---------------------------------------------------------------------------------------------------
SEEKMASK_PaintVector:
        MOVE.W    D7,D0                         ; D0 = row for SeekRgn
        MOVE.W    -daRectFlag(A6),D1            ; an even number, thus directly the index
        MOVE.W    SEEKMASK_PaintVector.RECTJMP(PC,D1.W),D1
        JMP       SEEKMASK_PaintVector.RECTJMP(PC,D1.W)
SEEKMASK_PaintVector.RECTJMP:
        DC.W      IGNORE_PAINTVECTOR-SEEKMASK_PaintVector.RECTJMP ; 0: the mask stays the same
        DC.W      A_PAINTVECTOR-SEEKMASK_PaintVector.RECTJMP ; 2: clipRgn
        DC.W      B_PAINTVECTOR-SEEKMASK_PaintVector.RECTJMP ; 4: visRgn
        DC.W      AB_PAINTVECTOR-SEEKMASK_PaintVector.RECTJMP ; 6: the 2 regions
A_PAINTVECTOR:
        LEA       -daStateA(A6),A1              ; only clipRgn is not a rectangle
SEEKMASK_PaintVector.JSRSEEK:
        JSR       SeekRgn(PC)                   ; one region: its buffer is the mask
        MOVE.L    scanBuf(A1),-daMaskBuf(A6)
IGNORE_PAINTVECTOR:
        RTS                                     ; the mask is complete
B_PAINTVECTOR:
        LEA       -daStateB(A6),A1              ; only visRgn is not a rectangle
        BRA.S     SEEKMASK_PaintVector.JSRSEEK
AB_PAINTVECTOR:
        LEA       -daStateA(A6),A1
        JSR       SeekRgn(PC)
        LEA       -daStateB(A6),A1
        JSR       SeekRgn(PC)
        ; 2 regions: mask = clipRgn AND visRgn.
        MOVEA.L   -daStateA+scanBuf(A6),A0
        MOVEA.L   -daStateB+scanBuf(A6),A1
        MOVEA.L   -daMaskBuf(A6),A2
        MOVE.W    -daBufSize(A6),D1
SEEKMASK_PaintVector.ABLOOP:
        MOVE.L    (A0)+,D0                      ; the longs of the two masks
        AND.L     (A1)+,D0
        MOVE.L    D0,(A2)+
        DBF       D1,SEEKMASK_PaintVector.ABLOOP
        RTS
