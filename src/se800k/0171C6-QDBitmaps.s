; 0171C6-QDBitmaps.s
; QuickDraw: bitmaps and stretch (Bitmaps.a, Stretch.a)
; $0171C6-$01804C
;
; These routines copy bitmaps, change their size, make masks from them, scroll them and pack them.
; Programs call them through traps. The ROM also uses CopyBits, for example in the Menu Manager, the
; Window Manager and the standard window definition functions.
;
; HOW COPYBITS WORKS. It looks if the destination is the bitmap of the current port:
;
;     yes    It calls the bitsProc of the port, or StdBits. StdBits records the bits in an open
;            picture. If the pen is visible, it calls StretchBits with clipRgn, visRgn and maskRgn.
;     no     It calls StretchBits directly. The clip regions of the port have no effect.
;
; If the 2 rectangles have the same size, StretchBits gives the work to RgnBlt. It also does this if
; ColorMap changes the mode to one with a pattern. In the other cases, it stretches. CopyMask does
; not use these routines. It cannot stretch, and no picture records it.
;
; HOW STRETCHBITS WORKS. It does one row at a time, with 3 buffers on the stack: the source row, the
; stretched row and the mask row. A counter tells when to go to the next source row. It adds the
; destination height for each source row, and subtracts the source height for each destination row.
;
; If the image becomes higher, the same row goes to the destination again. If it becomes lower, the
; code puts source rows together with OR. Thus a thin black line stays.
;
; SetupStretch selects the loop that changes the width. The ratio is the smaller width divided by
; the larger one, as a fraction of 65536. There are special loops for 1.5, 2, 3, 4, 6, 8 and 16
; times wider, and for 24, 32 and so on. There are 3 more for 3/4, 1/2 and 1/4. For all other
; ratios, StretchAny (wider) and SHRINK (less wide) do one dot at a time. If a clip region is not a
; rectangle, SeekRgn makes the mask row, as in RgnBlt.
;
; SEEDFILL AND CALCMASK. They use the same code, MakeMask. It starts with a destination that is all
; 1. A 0 is paint, and black dots of the source stop it. The paint moves until a cycle through the
; image makes no change. For CalcMask, the paint comes from all sides of the image. For SeedFill, it
; starts at one dot, and at the end the routine inverts the result.
;
; PACKED ROWS. PackBits makes groups. A count of 0 to 127 comes before count + 1 bytes to copy. A
; count of -1 to -127 comes before one byte, and the result has 1 - count copies of that byte.
; StdBits packs the rows of a bitmap in a picture with it, if a row has 8 bytes or more. PicItem
; uses UnpackBits.
;
; SCROLLRECT. It calculates 2 regions: the dots before the move and after it. Then it calls RgnBlt 2
; times. The first call moves the dots. The second call fills the area without new dots with bkPat.
; The caller gets this area as updateRgn.
;
; WHERE TO START. Read CopyBits, then StretchBits up to the call of RgnBlt, and its loop from
; .nextSrc to .done. Half and Double are the easiest loops for the width.
;
; FAULTS. StretchBits (in ONE_5, Double and TRIPLE), SHRINK, SeedFill and CalcMask have faults.

;---------------------------------------------------------------------------------------------------
; CopyBits                                                                                  $0171C6
;
; Copies a rectangle of a bitmap to a rectangle of the same or a different bitmap. If the 2
; rectangles have different sizes, the image changes its size. If the destination is the current
; port, the port's bitsProc does the work. Thus a picture can record it, and the port can clip it.
;
; PROCEDURE CopyBits(srcBits, dstBits: BitMap; srcRect, dstRect: Rect; mode: INTEGER; maskRgn:
; RgnHandle)
;
; In:    22(SP).L  address of the source bitmap
;        18(SP).L  address of the destination bitmap
;        14(SP).L  address of the source rectangle
;        10(SP).L  address of the destination rectangle
;        8(SP).W   transfer mode
;        4(SP).L   region that limits the copy, or NIL
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Bitmaps.a:189-275
;---------------------------------------------------------------------------------------------------
CopyBits:
        LINK.W    A6,#0
        MOVEM.L   D6-D7/A2-A4,-(SP)
        MOVEA.L   (A5),A4                       ; A4 = the QuickDraw globals
        MOVEA.L   (A4),A3                       ; A3 = thePort
        MOVEA.L   cbSrcBits(A6),A2
        MOVE.L    (A2),D7                       ; baseAddr of the source
        MOVE.L    screenBits(A4),D6
        ; If the source is the screen, the cursor can be in the source rectangle. Hide it, so that
        ; it does not get into the copy.
        CMP.L     D6,D7
        BNE.S     CopyBits.srcReady             ; not the screen
        MOVE.L    cbSrcRect(A6),-(SP)
        MOVE.L    bounds(A2),-(SP)              ; topLeft, to change srcRect to global coordinates
        JSR       ShieldCursor(PC)
        ; Find if the destination is the current port. The test compares only the address of the
        ; dots and the top left corner of the bitmap.
CopyBits.srcReady:
        MOVEA.L   cbDstBits(A6),A1
        MOVE.L    A3,D0
        BEQ.S     CopyBits.notPort              ; no current port
        BTST      #0,D0
        BNE.S     CopyBits.notPort              ; an odd address is not a port
        MOVE.L    portBits+baseAddr(A3),D0
        CMP.L     (A1),D0
        BNE.S     CopyBits.notPort              ; a different bitmap
        MOVE.L    portBits+bounds(A3),D0
        CMP.L     bounds(A1),D0
        BEQ.S     CopyBits.toPort               ; the same bitmap: use the port
        ; The destination is not the current port. Call StretchBits directly. The clip regions of
        ; the port do not apply, and wideOpen takes their place.
CopyBits.notPort:
        MOVE.L    A2,-(SP)
        MOVE.L    A1,-(SP)
        MOVE.L    cbSrcRect(A6),-(SP)
        MOVE.L    cbDstRect(A6),-(SP)
        MOVE.W    cbMode(A6),-(SP)
        MOVE.L    wideOpen(A4),-(SP)            ; first clip region
        MOVE.L    (SP),-(SP)                    ; second clip region: the same
        MOVE.L    cbMaskRgn(A6),-(SP)           ; third clip region
        BNE.S     CopyBits.stretch              ; the caller gave a region
        MOVE.L    wideOpen(A4),(SP)             ; NIL: no limit
CopyBits.stretch:
        JSR       StretchBits(PC)
        BRA.S     CopyBits.cleanUp
        ; The destination is the current port. The bitsProc gets no destination bitmap, because it
        ; draws in the port.
CopyBits.toPort:
        MOVE.L    A2,-(SP)
        MOVE.L    cbSrcRect(A6),-(SP)
        MOVE.L    cbDstRect(A6),-(SP)
        MOVE.W    cbMode(A6),-(SP)
        MOVE.L    cbMaskRgn(A6),-(SP)
        MOVE.L    grafProcs(A3),D0              ; the port's own drawing procedures, or NIL
        ; The MOVEA does not change the condition codes. The branch still sees grafProcs.
        MOVEA.L   ToolTable+4*$EB,A0            ; entry of the trap _StdBits ($A8EB), so a patch of that trap also works here
        BEQ.S     CopyBits.callProc             ; no own procedures
        MOVEA.L   D0,A0
        MOVEA.L   bitsProc(A0),A0
CopyBits.callProc:
        JSR       (A0)
        ; D6 and D7 are still equal if the source was the screen. Then ShowCursor cancels the
        ; ShieldCursor above.
CopyBits.cleanUp:
        CMP.L     D6,D7
        BNE.S     CopyBits.exit
        JSR       ShowCursor(PC)
CopyBits.exit:
        MOVEM.L   (SP)+,D6-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$16,SP                       ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; CopyMask                                                                                  $01726C
;
; Copies the dots of a bitmap for which a second bitmap, the mask, has a 1. The other dots of the
; destination do not change. If the destination has the same dots as the current port, the routine
; also clips to clipRgn and visRgn. There is no stretch: the routine uses only the top left corners
; of srcRect and maskRect.
;
; PROCEDURE CopyMask(srcBits, maskBits, dstBits: BitMap; srcRect, maskRect, dstRect: Rect)
;
; This routine does not use the bitsProc of the port, so a picture does not record the copy.
;
; In:    24(SP).L  address of the source bitmap
;        20(SP).L  address of the mask bitmap
;        16(SP).L  address of the destination bitmap
;        12(SP).L  address of the source rectangle
;        8(SP).L   address of the mask rectangle
;        4(SP).L   address of the destination rectangle
; Out:   none
; Uses:  A0
; Apple: QuickDraw 1984: Bitmaps.a:280-539
;---------------------------------------------------------------------------------------------------
CopyMask:
        LINK.W    A6,#-cmSaveStk
        MOVEM.L   D0-D7/A1-A4,-(SP)
        MOVE.L    SP,-cmSaveStk(A6)             ; the region buffers have a variable size, so the exit needs the old SP
        ; Select the 2 clip regions. They are clipRgn and visRgn of the port if the destination has
        ; the same dots as the port. If not, both are wideOpen.
        MOVEA.L   (A5),A2                       ; the QuickDraw globals
        MOVE.L    wideOpen(A2),-cmRgnA(A6)      ; no limit
        MOVE.L    wideOpen(A2),-cmRgnB(A6)
        MOVEA.L   (A2),A2                       ; thePort
        MOVEA.L   cmDstBits(A6),A4              ; A4 = the destination bitmap, for all parts below
        MOVEA.L   cmDstRect(A6),A3              ; A3 = the destination rectangle
        MOVE.L    portBits+baseAddr(A2),D0
        CMP.L     (A4),D0
        BNE.S     CopyMask.notPort              ; not the bitmap of the port
        MOVE.L    clipRgn(A2),-cmRgnA(A6)
        MOVE.L    visRgn(A2),-cmRgnB(A6)
        ; Find the rectangle that gets new dots. It is the part that dstRect, the bitmap, and the
        ; boxes of the 2 regions have in common.
CopyMask.notPort:
        MOVE.L    A3,-(SP)
        PEA       bounds(A4)
        MOVEA.L   -cmRgnA(A6),A0
        MOVEA.L   (A0),A0
        PEA       rgnBBox(A0)
        MOVEA.L   -cmRgnB(A6),A0
        MOVEA.L   (A0),A0
        PEA       rgnBBox(A0)
        MOVE.W    #4,-(SP)                      ; number of rectangles
        PEA       -cmMinRect(A6)
        JSR       RSect(PC)
        BEQ.W     CopyMask.exit                 ; nothing to draw
        JSR       HideCursor(PC)                ; always, also if the destination is not the screen
        ; The region buffers start at a word limit of the destination. Then a long of the buffer
        ; goes with a long of the destination, without a shift.
        MOVE.W    -cmMinRect+left(A6),D1
        SUB.W     bounds+left(A4),D1            ; global coordinate
        ANDI.W    #$FFF0,D1                     ; down to a multiple of 16 dots
        ADD.W     bounds+left(A4),D1            ; local coordinate again
        MOVE.W    D1,-cmBufLeft(A6)
        ; Make a buffer of one row for each region. A 1 in the buffer is a dot in the region. The
        ; loop runs 2 times: for region A, then for region B.
        MOVEA.L   -cmRgnA(A6),A0                ; region A
        LEA       -cmStateA(A6),A1
CopyMask.initRgn:
        MOVEA.L   (A0),A0                       ; A0 = the region
        CMPI.W    #rgnData,(A0)                 ; the size of a region that is a rectangle
        SEQ       D7                            ; D7 = -1: a rectangle
        MOVE.W    -cmMinRect+left(A6),D0        ; left limit
        MOVE.W    -cmMinRect+right(A6),D1       ; right limit
        MOVE.W    -cmBufLeft(A6),D2             ; start of the buffer
        JSR       InitRgn(PC)                   ; InitRgn leaves the buffer on the stack
        TST.B     D7
        BEQ.S     CopyMask.rgnReady             ; not a rectangle
        ; A rectangle has the same dots in each row. Fill the buffer one time, and give the state
        ; record limits that stop SeekRgn from any change to the buffer.
        MOVE.W    #-$7FFF,thisV(A1)             ; the buffer is good from here ..
        MOVE.W    #$7FFF,nextV(A1)              ; .. to here
        MOVEA.L   scanBuf(A1),A0                ; the buffer
        MOVE.W    -cmMinRect+left(A6),D3
        SUB.W     -cmBufLeft(A6),D3             ; first dot, from the start of the buffer
        MOVE.W    -cmMinRect+right(A6),D4
        SUB.W     -cmBufLeft(A6),D4             ; first dot after the rectangle
        JSR       XorSlab(PC)                   ; XorSlab sets these dots, as the buffer is 0
CopyMask.rgnReady:
        LEA       -cmStateB(A6),A0
        CMPA.L    A0,A1
        BEQ.S     CopyMask.setDst               ; region B was the last one
        MOVEA.L   A0,A1
        MOVEA.L   -cmRgnB(A6),A0                ; region B
        BRA.S     CopyMask.initRgn
        ; Address of the first destination long: baseAddr + row * rowBytes + word * 2.
CopyMask.setDst:
        MOVE.W    rowBytes(A4),D1
        EXT.L     D1
        MOVE.L    D1,-cmDstRow(A6)
        MOVE.W    -cmMinRect+top(A6),D0
        SUB.W     bounds+top(A4),D0             ; row in the bitmap
        MULU.W    D1,D0
        MOVEA.L   (A4),A0
        ADDA.L    D0,A0
        MOVE.W    -cmMinRect+left(A6),D0
        SUB.W     bounds+left(A4),D0            ; dot in the row
        LSR.W     #4,D0                         ; word in the row
        ADD.W     D0,D0
        ADDA.W    D0,A0
        MOVE.L    A0,-cmDstAddr(A6)
        ; The same for the source. D6 = the number of dots that a source row must move to the right,
        ; to agree with the words of the destination.
        MOVEA.L   cmSrcRect(A6),A1
        MOVEA.L   cmSrcBits(A6),A2
        MOVE.W    rowBytes(A2),D1
        EXT.L     D1
        MOVE.L    D1,-cmSrcRow(A6)
        MOVE.W    left(A3),D6                   ; left side of the destination ..
        SUB.W     bounds+left(A4),D6
        MOVE.W    left(A1),D1                   ; .. minus left side of the source, both global
        SUB.W     bounds+left(A2),D1
        SUB.W     D1,D6
        ANDI.W    #$F,D6                        ; D6 = shift, 0-15
        MOVE.W    -cmMinRect+top(A6),D0         ; first row of the destination ..
        SUB.W     (A3),D0
        ADD.W     (A1),D0                       ; .. in the coordinates of the source
        SUB.W     bounds+top(A2),D0
        MULU.W    rowBytes(A2),D0
        MOVEA.L   (A2),A0
        ADDA.L    D0,A0
        MOVE.W    -cmMinRect+left(A6),D0        ; first dot, also in the coordinates of the source
        SUB.W     left(A3),D0
        ADD.W     left(A1),D0
        SUB.W     bounds+left(A2),D0
        ADD.W     D6,D0                         ; the shift can move the start to the next word
        LSR.W     #4,D0
        ADD.W     D0,D0
        ADDA.W    D0,A0
        MOVE.L    A0,-cmSrcAddr(A6)
        ; The same for the mask. D7 = its shift.
        MOVEA.L   cmMaskRect(A6),A1
        MOVEA.L   cmMaskBits(A6),A2
        MOVE.W    rowBytes(A2),D1
        EXT.L     D1
        MOVE.L    D1,-cmMaskRow(A6)
        MOVE.W    left(A3),D7
        SUB.W     bounds+left(A4),D7
        MOVE.W    left(A1),D1
        SUB.W     bounds+left(A2),D1
        SUB.W     D1,D7
        ANDI.W    #$F,D7                        ; D7 = shift, 0-15
        MOVE.W    -cmMinRect+top(A6),D0
        SUB.W     (A3),D0
        ADD.W     (A1),D0
        SUB.W     bounds+top(A2),D0
        MULU.W    rowBytes(A2),D0
        MOVEA.L   (A2),A0
        ADDA.L    D0,A0
        MOVE.W    -cmMinRect+left(A6),D0
        SUB.W     left(A3),D0
        ADD.W     left(A1),D0
        SUB.W     bounds+left(A2),D0
        ADD.W     D7,D0
        LSR.W     #4,D0
        ADD.W     D0,D0
        ADDA.W    D0,A0
        MOVE.L    A0,-cmMaskAddr(A6)
        MOVE.W    -cmMinRect+top(A6),D5         ; D5 = the current row
        ; Each row: get the row of the 2 regions, and then do the longs from left to right.
CopyMask.nextRow:
        MOVE.W    D5,D0
        LEA       -cmStateA(A6),A1
        JSR       SeekRgn(PC)                   ; region A
        MOVE.W    D5,D0
        LEA       -cmStateB(A6),A1
        JSR       SeekRgn(PC)                   ; region B
        MOVEA.L   -cmStateA+scanBuf(A6),A0      ; buffer of region A
        MOVEA.L   -cmStateB+scanBuf(A6),A1      ; buffer of region B
        MOVEA.L   -cmSrcAddr(A6),A2
        MOVEA.L   -cmMaskAddr(A6),A3
        MOVEA.L   -cmDstAddr(A6),A4
        MOVE.W    -cmStateA+scanSize(A6),D3     ; longs in a row, minus 1
        ; Make a long from a position that is not at a word limit. Read 2 longs, the first one 2
        ; bytes back, and shift each of them. The low word of each result has correct dots. The 2
        ; low words together are the long.
CopyMask.nextLong:
        MOVE.L    -2(A2),D0
        LSR.L     D6,D0                         ; low word = dots 0-15
        SWAP      D0
        MOVE.L    (A2)+,D1
        LSR.L     D6,D1                         ; low word = dots 16-31
        MOVE.W    D1,D0                         ; D0 = 32 dots of the source
        MOVE.L    -2(A3),D1                     ; the same for the mask
        LSR.L     D7,D1
        SWAP      D1
        MOVE.L    (A3)+,D2
        LSR.L     D7,D2
        MOVE.W    D2,D1                         ; D1 = 32 dots of the mask
        AND.L     (A0)+,D1                      ; only in region A
        AND.L     (A1)+,D1                      ; and in region B
        AND.L     D1,D0                         ; source dots that go in
        NOT.L     D1
        AND.L     (A4),D1                       ; old dots that stay
        OR.L      D1,D0
        MOVE.L    D0,(A4)+
        DBF       D3,CopyMask.nextLong
        MOVE.L    -cmSrcRow(A6),D0              ; the next row of each bitmap
        ADD.L     D0,-cmSrcAddr(A6)
        MOVE.L    -cmMaskRow(A6),D0
        ADD.L     D0,-cmMaskAddr(A6)
        MOVE.L    -cmDstRow(A6),D0
        ADD.L     D0,-cmDstAddr(A6)
        ADDQ.W    #1,D5
        CMP.W     -cmMinRect+bottom(A6),D5      ; bottom
        BNE.S     CopyMask.nextRow
        JSR       ShowCursor(PC)
CopyMask.exit:
        MOVEA.L   -cmSaveStk(A6),SP             ; removes the region buffers too
        MOVEM.L   (SP)+,D0-D7/A1-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$18,SP                       ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SeedFill                                                                                  $0174AC
;
; Finds the dots that paint gets to if you put it at one dot, the seed. Black dots of the source
; stop the paint. The destination gets a 1 for each dot with paint.
;
; PROCEDURE SeedFill(srcPtr, dstPtr: Ptr; srcRow, dstRow, height, words, seedH, seedV: INTEGER)
;
; The routine puts one more argument, the edge, on the stack. Then it uses the code of CalcMask.
;
; In:    20(SP).L  address of the source image
;        16(SP).L  address of the destination image
;        14(SP).W  bytes in a source row
;        12(SP).W  bytes in a destination row
;        10(SP).W  height in rows
;        8(SP).W   width in words
;        6(SP).W   column of the seed
;        4(SP).W   row of the seed
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw 1984: Bitmaps.a:544-555
;---------------------------------------------------------------------------------------------------
SeedFill:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEQ     #-1,D0
        MOVE.L    D0,-(SP)                      ; edge = black: no paint comes from the outer side
        BRA.S     MakeMask

;---------------------------------------------------------------------------------------------------
; CalcMask                                                                                  $0174B4
;
; Finds the dots that paint does not get to if you put it around the image. Black dots of the source
; stop the paint. The destination gets a 1 for the black dots, and for the white dots with a closed
; black line around them.
;
; PROCEDURE CalcMask(srcPtr, dstPtr: Ptr; srcRow, dstRow, height, words: INTEGER)
;
; MakeMask does the work for CalcMask and SeedFill. It starts with a destination that is all 1, and
; a 0 is a dot with paint. From the edge, or from the seed, it moves the zeros to all sides where
; the source has no 1. In a cycle down, the work goes through each row to the right and back to the
; left. The next cycle goes up. The work ends when a cycle changes no dot.
;
; There is a fault: if the first cycle, which goes down, changes no dot, there is no cycle up. Then a
; seed at the lower end of a column does not go up. A system patch sets the flag for a change before
; the first cycle (AllB&WQDPatch.a:2119-2242).
;
; In:    16(SP).L  address of the source image
;        12(SP).L  address of the destination image
;        10(SP).W  bytes in a source row
;        8(SP).W   bytes in a destination row
;        6(SP).W   height in rows
;        4(SP).W   width in words
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw 1984: Bitmaps.a:563-754
;---------------------------------------------------------------------------------------------------
CalcMask:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEQ     #-1,D0
        MOVE.L    D0,-(SP)                      ; seed = (-1,-1): no seed
        CLR.L     -(SP)                         ; edge = white: paint comes from all sides
MakeMask:
        MOVE.L    A0,-(SP)
        LINK.W    A6,#-mkSaveStk
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVE.L    SP,-mkSaveStk(A6)
        MOVE.W    mkWords(A6),D5                ; D5 = words - 1, for all parts below
        BLE.W     CalcMask.exit                 ; no width
        SUBQ.W    #1,D5
        SUBQ.W    #1,mkHeight(A6)
        BLT.W     CalcMask.exit                 ; no height
        ; Set the destination to 1 in all dots: no paint.
        MOVE.W    mkWords(A6),D0
        ADD.W     D0,D0
        MOVE.W    mkDstRow(A6),D1
        SUB.W     D0,D1                         ; bytes between the end of a row and the next row
        MOVE.W    D1,-mkDstBump(A6)
        MOVEA.L   mkDstPtr(A6),A2
        MOVEQ     #-1,D0
        MOVE.W    mkHeight(A6),D3
CalcMask.blackRow:
        MOVE.W    D5,D2
CalcMask.blackWord:
        MOVE.W    D0,(A2)+
        DBF       D2,CalcMask.blackWord
        ADDA.W    D1,A2
        DBF       D3,CalcMask.blackRow
        ; For SeedFill, put paint on the seed dot.
        MOVE.W    mkSeedV(A6),D0
        BLT.S     CalcMask.noSeed               ; no seed
        MULU.W    mkDstRow(A6),D0
        MOVEA.L   mkDstPtr(A6),A0
        ADDA.L    D0,A0
        MOVE.W    mkSeedH(A6),D0
        MOVE.W    D0,D1
        LSR.W     #3,D0                         ; byte in the row
        NOT.W     D1                            ; bit 7 is the left dot. BCLR uses only the 3 low bits
        BCLR      D1,0(A0,D0.W)                 ; paint
        ; Make a row of edge dots on the stack. It takes the place of the row above the first row.
CalcMask.noSeed:
        MOVE.L    mkEdge(A6),D6
        MOVE.W    D5,D1
CalcMask.edgeWord:
        MOVE.W    D6,-(SP)
        DBF       D1,CalcMask.edgeWord
        MOVEA.L   mkSrcPtr(A6),A0
        MOVEA.L   mkDstPtr(A6),A2
        ; Each cycle starts here. A0 = source row, A2 = destination row, and A1 = the row before it
        ; in the direction of the cycle.
CalcMask.nextPass:
        SF        D7                            ; D7 = 0: no change
        MOVE.W    mkHeight(A6),D4
        MOVEA.L   SP,A1                         ; before the first row, there is the edge
        ; To the right. The high word of D1 is the result of the word at the left. Its lowest bit is
        ; the dot beside this word.
CalcMask.nextRow:
        MOVE.L    D6,D1                         ; at the left of the row, there is the edge
        MOVE.W    D5,D3
CalcMask.rightWord:
        MOVE.W    (A2),D1
        BNE.S     CalcMask.rightWork            ; not full of paint
        ADDQ.W    #2,A0
        ADDQ.W    #2,A1
        ADDQ.W    #2,A2
        SWAP      D1                            ; all paint: go to the next word
        DBF       D3,CalcMask.rightWord
        BRA.W     CalcMask.leftHalf             ; end of the row
CalcMask.rightWork:
        MOVE.W    (A0)+,D2                      ; D2 = the source
        AND.W     (A1)+,D1                      ; paint from the row before
        OR.W      D2,D1                         ; but black dots get no paint
        BRA.S     CalcMask.rightTry
        ; Move the paint one dot to the right, until this makes no change. LSR.L also moves the
        ; lowest bit of the high word into this word.
CalcMask.rightMore:
        MOVE.W    D0,D1
CalcMask.rightTry:
        MOVE.L    D1,D0
        LSR.L     #1,D0                         ; the dots one to the right
        AND.W     D1,D0                         ; a dot gets paint from its left side
        OR.W      D2,D0                         ; but not a black dot
        CMP.W     D1,D0
        BNE.S     CalcMask.rightMore            ; a change: again
        CMP.W     (A2),D1
        BEQ.S     CalcMask.rightSame            ; the same as before this cycle
        ST        D7                            ; something changed: one more cycle is necessary
CalcMask.rightSame:
        MOVE.W    D1,(A2)+
        SWAP      D1                            ; this result is for the word at the right
        DBF       D3,CalcMask.rightWord
        ; Back to the left, in the same row. The high word of D1 is now the word at the right. ROL.L
        ; moves its highest bit into bit 0.
CalcMask.leftHalf:
        MOVE.L    D6,D1
        MOVE.W    D5,D3
CalcMask.leftWord:
        MOVE.W    -(A2),D1
        BNE.S     CalcMask.leftWork             ; not full of paint
        SUBQ.W    #2,A0
        SUBQ.W    #2,A1
        SWAP      D1
        DBF       D3,CalcMask.leftWord
        BRA.S     CalcMask.rowDone              ; start of the row
CalcMask.leftWork:
        MOVE.W    -(A0),D2
        AND.W     -(A1),D1                      ; paint from the row before
        OR.W      D2,D1                         ; but black dots get no paint
        BRA.S     CalcMask.leftTry
CalcMask.leftMore:
        MOVE.W    D0,D1
CalcMask.leftTry:
        MOVE.L    D1,D0
        ROL.L     #1,D0
        AND.W     D1,D0                         ; a dot gets paint from its right side
        OR.W      D2,D0
        CMP.W     D1,D0
        BNE.S     CalcMask.leftMore             ; a change: again
        CMP.W     (A2),D1
        BEQ.S     CalcMask.leftSame             ; the same
        ST        D7                            ; one more cycle is necessary
        MOVE.W    D1,(A2)
CalcMask.leftSame:
        SWAP      D1
        DBF       D3,CalcMask.leftWord
CalcMask.rowDone:
        ADDA.W    mkSrcRow(A6),A0
        ADDA.W    mkDstRow(A6),A2
        MOVEA.L   A2,A1
        SUBA.W    mkDstRow(A6),A1               ; the row that is now complete
        DBF       D4,CalcMask.nextRow
        ; Turn the direction. The next cycle goes through the same rows from the other end. The edge
        ; row on the stack is good for the two ends.
        NEG.W     mkSrcRow(A6)
        NEG.W     mkDstRow(A6)
        ADDA.W    mkSrcRow(A6),A0
        ADDA.W    mkDstRow(A6),A2               ; back to the last row
        TST.B     D7
        BNE.W     CalcMask.nextPass             ; a change: one more cycle
        ; CalcMask is complete. For SeedFill, invert the result: 1 = paint.
        TST.W     D6
        BPL.S     CalcMask.exit                 ; edge = 0: CalcMask
        MOVE.W    -mkDstBump(A6),D1
        MOVEA.L   mkDstPtr(A6),A2
        MOVE.W    mkHeight(A6),D3
CalcMask.invertRow:
        MOVE.W    D5,D2
CalcMask.invertWord:
        NOT.W     (A2)+
        DBF       D2,CalcMask.invertWord
        ADDA.W    D1,A2
        DBF       D3,CalcMask.invertRow
CalcMask.exit:
        MOVEA.L   -mkSaveStk(A6),SP             ; removes the edge row too
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$18,SP                       ; the arguments, the seed and the edge
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; ScrollRect                                                                                $01760A
;
; Moves the dots of a rectangle in the current port, and gives the area that the application must
; draw again. The routine fills that area with the background pattern of the port. Only dots in
; visRgn and clipRgn change.
;
; PROCEDURE ScrollRect(dstRect: Rect; dh, dv: INTEGER; updateRgn: RgnHandle)
;
; In:    12(SP).L  address of the rectangle
;        10(SP).W  distance to the right
;        8(SP).W   distance down
;        4(SP).L   region that gets the area to draw again
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw 1984: Bitmaps.a:759-884
;---------------------------------------------------------------------------------------------------
ScrollRect:
        LINK.W    A6,#-srSrcRect
        MOVEM.L   D6-D7/A3-A4,-(SP)
        MOVEA.L   (A5),A4                       ; A4 = the QuickDraw globals
        MOVEA.L   (A4),A3                       ; A3 = thePort
        TST.W     pnVis(A3)
        BLT.W     ScrollRect.noScroll           ; the pen is hidden: no drawing
        TST.L     srDhDv(A6)                    ; dh and dv together
        BEQ.W     ScrollRect.noScroll           ; no distance
        CLR.L     -(SP)
        JSR       NewRgn(PC)
        MOVE.L    (SP)+,D7                      ; D7 = srcRgn: the area that can change
        CLR.L     -(SP)
        JSR       NewRgn(PC)
        MOVE.L    (SP)+,D6                      ; D6 = dstRgn: the area where the dots go
        ; srcRgn = dstRect, but only its part in visRgn and clipRgn.
        MOVE.L    D7,-(SP)
        MOVE.L    srDstRect(A6),-(SP)
        JSR       RectRgn(PC)
        MOVE.L    D7,-(SP)
        MOVE.L    visRgn(A3),-(SP)
        MOVE.L    D7,-(SP)
        JSR       SectRgn(PC)
        MOVE.L    D7,-(SP)
        MOVE.L    clipRgn(A3),-(SP)
        MOVE.L    D7,-(SP)
        JSR       SectRgn(PC)
        ; dstRgn = srcRgn at its new position.
        MOVE.L    D7,-(SP)
        MOVE.L    D6,-(SP)
        JSR       CopyRgn(PC)
        MOVE.L    D6,-(SP)
        MOVE.L    srDhDv(A6),-(SP)              ; dh and dv, as 2 arguments in one long
        JSR       OffsetRgn(PC)
        ; The source rectangle is dstRect, moved back by the distance.
        MOVEA.L   srDstRect(A6),A0
        MOVE.L    (A0)+,-srSrcRect(A6)
        MOVE.L    (A0)+,-srSrcRect+botRight(A6)
        MOVE.L    srDhDv(A6),D0
        SUB.W     D0,-srSrcRect+left(A6)        ; minus dh
        SUB.W     D0,-srSrcRect+right(A6)
        SWAP      D0                            ; dv
        SUB.W     D0,-srSrcRect+top(A6)
        SUB.W     D0,-srSrcRect+bottom(A6)
        ; updateRgn = srcRgn minus dstRgn: the dots that nothing moves to.
        MOVE.L    D7,-(SP)
        MOVE.L    D6,-(SP)
        MOVE.L    srUpdateRgn(A6),-(SP)
        JSR       DiffRgn(PC)
        ; The cursor must not move with the dots.
        MOVE.L    srDstRect(A6),-(SP)
        MOVE.L    portBits+bounds(A3),-(SP)
        JSR       ShieldCursor(PC)
        ; Copy the dots that are in srcRgn before and after the move.
        PEA       portBits(A3)                  ; source bitmap
        MOVE.L    (SP),-(SP)                    ; destination bitmap: the same
        PEA       -srSrcRect(A6)
        MOVE.L    srDstRect(A6),-(SP)
        CLR.W     -(SP)                         ; mode srcCopy
        CLR.L     -(SP)                         ; no pattern
        MOVE.L    D6,-(SP)                      ; clip regions: dstRgn ..
        MOVE.L    D7,-(SP)                      ; .. srcRgn ..
        MOVE.L    wideOpen(A4),-(SP)            ; .. and no third limit
        JSR       RgnBlt(PC)
        ; Fill updateRgn with the background pattern.
        PEA       portBits(A3)
        MOVE.L    (SP),-(SP)
        MOVE.L    srDstRect(A6),-(SP)
        MOVE.L    (SP),-(SP)
        MOVE.W    #patCopy,-(SP)
        PEA       bkPat(A3)
        MOVE.L    srUpdateRgn(A6),-(SP)
        MOVE.L    wideOpen(A4),-(SP)
        MOVE.L    (SP),-(SP)
        JSR       RgnBlt(PC)
        JSR       ShowCursor(PC)
        MOVEA.L   D7,A0
        _DisposHandle                           ; release the 2 regions
        MOVEA.L   D6,A0
        _DisposHandle
        BRA.S     ScrollRect.exit
        ; Nothing moves, thus there is nothing to draw again.
ScrollRect.noScroll:
        MOVE.L    srUpdateRgn(A6),-(SP)
        JSR       SetEmptyRgn(PC)
ScrollRect.exit:
        MOVEM.L   (SP)+,D6-D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$C,SP                        ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; PackBits                                                                                  $017708
;
; Packs a row of bytes. 3 or more equal bytes become 2 bytes: a count and the value. All other bytes
; stay as they are, in groups with a count before each group.
;
; PROCEDURE PackBits(VAR srcPtr, dstPtr: Ptr; srcBytes: INTEGER)
;
; A count n of 0 to 127: n + 1 bytes follow, copy them. A count of -1 to -127: one byte follows,
; write it 1 - n times. The count has one byte, thus Apple's limit for srcBytes is 127. The routine
; does not test this. The system patch divides longer rows into parts of 127 bytes
; (PackBitsPatch.a:145-179).
;
; The routine looks at up to 2 bytes after the end of the source. They do not change the result
; after UnpackBits.
;
; In:    10(SP).L  address of the source pointer
;        6(SP).L   address of the destination pointer
;        4(SP).W   number of bytes to pack
; Out:   the source pointer   moved by srcBytes
;        the destination pointer   the first free byte
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw 1984: Bitmaps.a:889-973
; Doc:   Technote 1023 (limit of 127 bytes before System 6.0.2)
;---------------------------------------------------------------------------------------------------
PackBits:
        MOVE.L    A2,-(SP)                      ; now each argument is 4 bytes farther from SP
        MOVEA.L   $E(SP),A0
        MOVEA.L   (A0),A0                       ; A0 = source
        MOVEA.L   $A(SP),A1
        MOVEA.L   (A1),A1                       ; A1 = destination
        MOVE.W    8(SP),D1
        SUBQ.W    #1,D1                         ; D1 = bytes after the current byte
        BLT.S     PackBits.exit                 ; no bytes
        MOVE.B    (A0)+,D0                      ; D0 = the current byte
        BRA.S     PackBits.newGroup
        ; A run of equal bytes ended, but not the source. Write its count and start a new group.
PackBits.endRun:
        MOVE.B    -1(A0),D0                     ; the byte after the run
        SUB.W     A0,D2
        ADDQ.W    #1,D2                         ; 1 - the number of equal bytes
        MOVE.B    D2,(A2)
        ; Start of a group. D2 = low word of its source address + 1, A2 = the place of its count.
PackBits.newGroup:
        MOVE.W    A0,D2
        MOVEA.L   A1,A2
        CLR.B     (A1)+                         ; keep space for the count
        CMP.B     (A0),D0
        BNE.S     PackBits.copyByte             ; not equal
        CMP.B     1(A0),D0
        BNE.S     PackBits.copyByte             ; only 2 equal bytes
        BRA.S     PackBits.run                  ; 3 equal bytes: a run
        ; Copy bytes until 3 equal bytes follow.
PackBits.nextCopy:
        MOVE.B    (A0)+,D0
        CMP.B     (A0),D0
        BNE.S     PackBits.copyByte
        CMP.B     1(A0),D0
        BEQ.S     PackBits.runFound             ; 3 equal bytes: end this group
PackBits.copyByte:
        MOVE.B    D0,(A1)+
        DBF       D1,PackBits.nextCopy
        ; The source ends in a copy group.
        SUB.W     A0,D2
        NEG.W     D2                            ; number of bytes - 1
        MOVE.B    D2,(A2)
        BRA.S     PackBits.exit
        ; A run starts here. The current byte is its first byte.
PackBits.runFound:
        TST.W     D1
        BEQ.S     PackBits.copyByte             ; the last byte of the source: the other 2 are not part of it
        SUB.W     A0,D2
        NOT.W     D2                            ; -x - 1 = NOT x: the number of copied bytes - 1
        MOVE.B    D2,(A2)
        MOVE.L    A0,D2                         ; a new group, for the run
        MOVEA.L   A1,A2
        CLR.B     (A1)+
        ; Find the end of the run. If the current byte is the last one of the source, the count
        ; becomes 0. That is a copy group of 1 byte, thus it is also correct.
PackBits.run:
        MOVE.B    D0,(A1)+
PackBits.nextEqual:
        CMP.B     (A0)+,D0
        DBNE      D1,PackBits.nextEqual
        BEQ.S     PackBits.lastRun              ; end of the source
        SUBQ.W    #1,D1                         ; DBNE does not count the byte that is different
        BGE.S     PackBits.endRun               ; more source bytes
PackBits.lastRun:
        SUB.W     A0,D2
        ADDQ.W    #1,D2
        MOVE.B    D2,(A2)
        ; Give the new pointers. For a negative srcBytes, the source pointer also moves, by srcBytes
        ; as a number without a sign.
PackBits.exit:
        MOVEQ     #0,D0
        MOVE.W    8(SP),D0                      ; srcBytes
        MOVEA.L   $E(SP),A0                     ; srcPtr
        ADD.L     D0,(A0)
        MOVEA.L   $A(SP),A2                     ; dstPtr
        MOVE.L    A1,(A2)
        MOVEA.L   (SP)+,A2
PackUnpackExit:
        MOVEA.L   (SP)+,A0
        ADDA.W    #$A,SP                        ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; UnpackBits                                                                                $017798
;
; Unpacks data from PackBits, until the destination has the given number of bytes. The routine does
; this test only between groups. Thus bad data can write up to 127 bytes after the end of the
; destination.
;
; PROCEDURE UnpackBits(VAR srcPtr, dstPtr: Ptr; dstBytes: INTEGER)
;
; In:    10(SP).L  address of the source pointer
;        6(SP).L   address of the destination pointer
;        4(SP).W   number of bytes after the data is unpacked
; Out:   the source pointer   the byte after the packed data
;        the destination pointer   the byte after the unpacked data
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw 1984: Bitmaps.a:985-1013
;---------------------------------------------------------------------------------------------------
UnpackBits:
        MOVEA.L   $A(SP),A0                     ; address of srcPtr
        MOVEA.L   (A0),A0                       ; A0 = source
        MOVEA.L   6(SP),A1                      ; address of dstPtr
        MOVEA.L   (A1),A1                       ; A1 = destination
        MOVE.W    4(SP),D2                      ; dstBytes
        EXT.L     D2
        ADD.L     A1,D2                         ; D2 = end of the destination
        BRA.S     UnpackBits.nextGroup
UnpackBits.copyGroup:
        EXT.W     D1                            ; 0 to 127: copy this number + 1 bytes
UnpackBits.copyByte:
        MOVE.B    (A0)+,(A1)+
        DBF       D1,UnpackBits.copyByte
UnpackBits.nextGroup:
        CMPA.L    D2,A1
        BCC.S     UnpackBits.exit               ; complete
        MOVE.B    (A0)+,D1                      ; the count
        BPL.S     UnpackBits.copyGroup          ; a copy group
        NEG.B     D1
        ; $80 stays $80 after NEG.B, and this sets the overflow flag. The routine ignores this
        ; count.
        BVS.S     UnpackBits.nextGroup
        EXT.W     D1
        MOVE.B    (A0)+,D0                      ; the value to repeat
UnpackBits.fillByte:
        MOVE.B    D0,(A1)+
        DBF       D1,UnpackBits.fillByte
        BRA.S     UnpackBits.nextGroup
UnpackBits.exit:
        MOVE.L    A0,D0
        MOVEA.L   $A(SP),A0                     ; srcPtr
        MOVE.L    D0,(A0)
        MOVEA.L   6(SP),A0                      ; dstPtr
        MOVE.L    A1,(A0)
        BRA.S     PackUnpackExit

;---------------------------------------------------------------------------------------------------
; StretchBits                                                                               $0177DE
;
; Copies a rectangle of dots to a rectangle of a different size. This is the base of CopyBits, and
; of all text that DrText does not write directly into the bitmap. If the 2 rectangles have the same
; size, RgnBlt does the work.
;
; PROCEDURE StretchBits(srcBits, dstBits: BitMap; srcRect, dstRect: Rect; mode: INTEGER; rgnA, rgnB,
; rgnC: RgnHandle)
;
; The routine stretches one row at a time into a buffer on the stack. Then it writes that row to the
; destination, one time or more. If the image becomes smaller, the routine puts some source rows
; together with OR. Thus a thin black line does not go away, but a thin white line can.
;
; Limits: the mode must be 0 to 7. If the sizes are different, the 2 bitmaps must not overlap. If
;         bit 3 of the mode is set, RgnBlt gets sbPat as its pattern. This value is not defined if
;         ColorMap did not write it. If the sizes are different, the routine draws nothing for
;         other modes above 15.
;
; In:    30(SP).L  address of the source bitmap
;        26(SP).L  address of the destination bitmap
;        22(SP).L  address of the source rectangle
;        18(SP).L  address of the destination rectangle
;        16(SP).W  transfer mode: bits 0-1 = copy, OR, XOR, clear. Bit 2 = invert the source
;        12(SP).L  first clip region
;        8(SP).L   second clip region
;        4(SP).L   third clip region
; Out:   none
; Uses:  A0
; Apple: QuickDraw 1984: Stretch.a:6-486
;---------------------------------------------------------------------------------------------------
StretchBits:
        LINK.W    A6,#-sbFraction
        MOVEM.L   D0-D7/A1-A4,-(SP)
        MOVE.L    SP,-sbSaveStk(A6)             ; the buffers have a variable size, so the exit needs the old SP
        ; Compare the sizes of the 2 rectangles. Each size is one long: height in the high word,
        ; width in the low word.
        MOVEA.L   sbDstRect(A6),A0
        MOVE.W    bottom(A0),D0
        SUB.W     (A0),D0                       ; D0 = destination size
        SWAP      D0
        MOVE.W    right(A0),D0
        SUB.W     left(A0),D0
        MOVEA.L   sbSrcRect(A6),A0
        MOVE.W    bottom(A0),D1
        SUB.W     (A0),D1                       ; D1 = source size
        SWAP      D1
        MOVE.W    right(A0),D1
        SUB.W     left(A0),D1
        CMP.L     D0,D1
        BNE.S     StretchBits.stretch           ; different sizes
        ; RgnBlt does the work if the sizes are the same, or if the mode uses a pattern.
StretchBits.useRgnBlt:
        MOVE.L    sbSrcBits(A6),-(SP)
        MOVE.L    sbDstBits(A6),-(SP)
        MOVE.L    sbSrcRect(A6),-(SP)
        MOVE.L    sbDstRect(A6),-(SP)
        MOVE.W    sbMode(A6),-(SP)
        MOVE.L    -sbPat(A6),-(SP)              ; only good if the code came here from ColorMap
        MOVE.L    sbRgnA(A6),-(SP)
        MOVE.L    sbRgnB(A6),-(SP)
        MOVE.L    sbRgnC(A6),-(SP)
        JSR       RgnBlt(PC)
        BRA.W     sbGoHome
        ; Select the loop that makes a row wider or narrower.
StretchBits.stretch:
        MOVE.L    D0,-sbNumer(A6)
        MOVE.L    D1,-sbDenom(A6)
        JSR       SetupStretch(PC)
        MOVE.L    A0,-sbRatioCase(A6)
        MOVE.W    D0,-sbFraction(A6)
        ; ColorMap changes the mode if the colors of the port make this necessary. It can also
        ; select a black pattern.
        MOVE.W    sbMode(A6),-(SP)
        MOVE.L    -sbPat(A6),-(SP)
        JSR       ColorMap(PC)
        MOVE.L    (SP)+,-sbPat(A6)              ; ColorMap leaves its arguments on the stack
        MOVE.W    (SP)+,D2                      ; D2 = the mode, possibly changed
        MOVE.W    D2,D3
        ROR.W     #4,D3                         ; bit 3 to the carry flag: the mode uses a pattern
        BCS.S     StretchBits.useRgnBlt
        MOVE.W    D2,sbMode(A6)
        ; Find the rectangle that gets new dots. It is the part that dstRect, the bitmap, and the
        ; boxes of the 3 regions have in common.
        MOVEA.L   sbDstBits(A6),A3              ; A3 = the destination bitmap, until the rows start
        MOVE.L    sbDstRect(A6),-(SP)
        PEA       bounds(A3)
        MOVEA.L   sbRgnA(A6),A0
        MOVEA.L   (A0),A0
        PEA       rgnBBox(A0)
        MOVEA.L   sbRgnB(A6),A0
        MOVEA.L   (A0),A0
        PEA       rgnBBox(A0)
        MOVEA.L   sbRgnC(A6),A0
        MOVEA.L   (A0),A0
        PEA       rgnBBox(A0)
        MOVE.W    #5,-(SP)                      ; number of rectangles
        PEA       -sbMinRect(A6)
        JSR       RSect(PC)
        BEQ.W     sbGoHome                      ; nothing to draw
        PEA       -sbMinRect(A6)                ; hide the cursor if it is in this rectangle
        MOVE.L    bounds(A3),-(SP)
        JSR       ShieldCursor(PC)
        ; Make the source row buffer on the stack. If the source has a width of 0, the count becomes
        ; 2048 longs. The routine then takes 8 KB of the stack, and the stretched rows are white.
        ; A loop can read after the end of this row. One more long is sufficient for all loops but 2:
        ; QRTR can read 3 longs too many. The last 2 are then the saved D0 and D1. SHRINK can read a
        ; large part of the stack. The dots from there go to the right of the destination rectangle,
        ; where the mask stops them. The description of SHRINK gives an exception.
        MOVE.W    -sbDenom+h(A6),D0
        SUBQ.W    #1,D0
        LSR.W     #5,D0                         ; 32 dots in a long
        MOVE.W    D0,-sbSrcLongs(A6)
        CLR.L     -(SP)                         ; one more long at the right
StretchBits.clearSrc:
        CLR.L     -(SP)
        DBF       D0,StretchBits.clearSrc
        MOVE.L    SP,-sbSrcBuf(A6)
        ; Make the buffer for the stretched row. The loops write in groups. StretchCopy, SIX and
        ; Eight can write 4 bytes after the end, and the other loops 2 bytes or less. The copy loops
        ; can read 1 long after the end. Thus one more long is sufficient. No code uses the second
        ; one. The 1984 source does not give a reason for it (Stretch.a:196-197).
        MOVE.W    -sbNumer+h(A6),D0
        SUBQ.W    #1,D0
        LSR.W     #5,D0
        MOVE.W    D0,-sbDstLongs(A6)
        CLR.L     -(SP)
        CLR.L     -(SP)
StretchBits.clearDst:
        CLR.L     -(SP)
        DBF       D0,StretchBits.clearDst
        MOVE.L    SP,-sbDstBuf(A6)
        ; Make the mask row. Its first dot is at a word limit of the destination.
        MOVEA.L   sbDstRect(A6),A0
        MOVE.W    left(A0),D1
        SUB.W     bounds+left(A3),D1
        ANDI.W    #$FFF0,D1                     ; down to a multiple of 16 dots, in global coordinates
        ADD.W     bounds+left(A3),D1            ; local again
        MOVE.W    D1,-sbBufLeft(A6)
        MOVE.W    -sbMinRect+right(A6),D0       ; right side of the part to draw
        SUB.W     D1,D0
        LSR.W     #5,D0
        MOVE.W    D0,-sbBufSize(A6)
StretchBits.clearMask:
        CLR.L     -(SP)
        DBF       D0,StretchBits.clearMask
        MOVE.L    SP,-sbMaskBuf(A6)
        ; Set the limits of the 3 state records as for a rectangle. This has no effect.
        ; SEEKMASK_Stretch does not use the record of a rectangle, and InitRgn writes the limits for
        ; the other regions.
        MOVE.W    #$7FFF,D0
        MOVE.W    D0,-sbStateA+nextV(A6)
        MOVE.W    D0,-sbStateB+nextV(A6)
        MOVE.W    D0,-sbStateC+nextV(A6)
        NEG.W     D0
        MOVE.W    D0,-sbStateA+thisV(A6)
        MOVE.W    D0,-sbStateB+thisV(A6)
        MOVE.W    D0,-sbStateC+thisV(A6)
        ; Make a state record and a buffer for each region that is not a rectangle. A rectangle
        ; needs none, because sbMinRect has its limits already.
        MOVEQ     #rgnData,D7                   ; the size of a region that is a rectangle
        CLR.W     D5                            ; D5 = sbRectFlag: all are rectangles
        MOVEA.L   sbRgnA(A6),A0
        MOVEA.L   (A0),A0
        CMP.W     (A0),D7
        BEQ.S     StretchBits.doRgnB            ; rgnA is a rectangle
        ADDQ.W    #2,D5
        LEA       -sbStateA(A6),A1
        BSR.S     INITONE_Stretch
StretchBits.doRgnB:
        MOVEA.L   sbRgnB(A6),A0
        MOVEA.L   (A0),A0
        CMP.W     (A0),D7
        BEQ.S     StretchBits.doRgnC            ; rgnB is a rectangle
        ADDQ.W    #4,D5
        LEA       -sbStateB(A6),A1
        BSR.S     INITONE_Stretch
StretchBits.doRgnC:
        MOVEA.L   sbRgnC(A6),A0
        MOVEA.L   (A0),A0
        CMP.W     (A0),D7
        BEQ.S     sbRegionsReady                ; rgnC is a rectangle
        ADDQ.W    #8,D5
        LEA       -sbStateC(A6),A1
        ; The address of the next step goes on the stack as a return address. Then the code
        ; continues into INITONE_Stretch, as if it called it.
        PEA       sbRegionsReady(PC)

;---------------------------------------------------------------------------------------------------
; INITONE_Stretch                                                                           $017972
;
; Makes the state record and the row buffer of one clip region, for StretchBits. The buffer stays on
; the stack after the return. After this short routine, the code of StretchBits continues at
; sbRegionsReady.
;
; In:    A0.L  address of the region
;        A1.L  its state record in the frame
;        A6.L  frame of StretchBits
; Out:   SP    lower, by the size of the buffer
; Uses:  D0-D2, A0
; Apple: QuickDraw 1984: Stretch.a:271-274
;---------------------------------------------------------------------------------------------------
INITONE_Stretch:
        MOVE.W    -sbMinRect+left(A6),D0        ; left limit
        MOVE.W    -sbMinRect+right(A6),D1       ; right limit
        MOVE.W    -sbBufLeft(A6),D2             ; first dot of the buffer
        JMP       InitRgn(PC)                   ; InitRgn returns to the caller
sbRegionsReady:
        ; StretchBits continues here. If all regions are rectangles, the mask is the same for all
        ; rows. Make it now.
        MOVE.W    D5,-sbRectFlag(A6)
        BNE.S     INITONE_Stretch.modeSetup     ; there is a region that is not a rectangle
        MOVEA.L   -sbMaskBuf(A6),A0
        MOVE.W    -sbMinRect+left(A6),D3
        SUB.W     -sbBufLeft(A6),D3             ; first dot, from the start of the buffer
        MOVE.W    -sbMinRect+right(A6),D4
        SUB.W     -sbBufLeft(A6),D4             ; first dot after the rectangle
        JSR       XorSlab(PC)                   ; XorSlab sets these dots, as the buffer is 0
        ; Select the copy loop for the mode. D7 = -1 if the mode inverts the source. The loops do an
        ; EOR with D7.
INITONE_Stretch.modeSetup:
        MOVEQ     #0,D7
        MOVE.W    sbMode(A6),D2
        BMI.W     INITONE_Stretch.done          ; a negative mode: no drawing
        BCLR      #2,D2                         ; modes 4-7 are modes 0-3 with an inverted source
        BEQ.S     INITONE_Stretch.modeIndex
        NOT.L     D7
INITONE_Stretch.modeIndex:
        CMPI.W    #7,D2
        BGT.W     INITONE_Stretch.done          ; not a mode for bitmaps: no drawing. Here modes 8 to 15 are not possible
        LEA       sbModeTable(PC),A0            ; the distance of each loop from this table
        MOVE.B    0(A0,D2.W),D2
        SUBA.W    D2,A0                         ; address of the loop
        MOVE.L    A0,-sbModeCase(A6)
        ; Find the end of the source bitmap. D5 = the number of dots that a row must move to the
        ; right to start at a word limit.
        MOVEA.L   sbSrcBits(A6),A2
        MOVE.W    rowBytes(A2),D0
        EXT.L     D0
        MOVE.L    D0,-sbSrcRow(A6)
        MOVE.W    bounds+bottom(A2),D1          ; number of rows
        SUB.W     bounds+top(A2),D1
        MULU.W    D0,D1
        ADD.L     (A2),D1
        ADDQ.L    #2,D1                         ; a margin, because the row loops read from address - 2
        MOVE.L    D1,-sbSrcLimit(A6)
        MOVEA.L   sbSrcRect(A6),A0
        MOVE.W    left(A0),D1
        SUB.W     bounds+left(A2),D1
        MOVE.W    D1,D5
        NEG.W     D5                            ; a left side that is not at a word limit moves to the next word
        ANDI.W    #$F,D5                        ; D5 = shift, 0-15
        ; Address of the first source row. If srcRect starts above the source bitmap, the row is
        ; negative. MULU then gives a large address after sbSrcLimit, and the routine draws nothing.
        MOVE.W    (A0),D0                       ; top
        SUB.W     bounds+top(A2),D0
        MULU.W    rowBytes(A2),D0
        MOVEA.L   (A2),A0
        ADDA.L    D0,A0
        ADD.W     D5,D1
        ASR.W     #4,D1                         ; word in the row
        ADDA.W    D1,A0
        ADDA.W    D1,A0
        MOVE.L    A0,-sbSrcAddr(A6)
        ; Do the same for the destination. D6 = the number of dots that the stretched row must move
        ; to the right. Dot 0 of the buffer is the left side of dstRect, also if that is not in
        ; sbMinRect. The mask then stops the dots that are too far to the left.
        MOVE.W    rowBytes(A3),D0
        EXT.L     D0
        MOVE.L    D0,-sbDstRow(A6)
        MOVEA.L   sbDstRect(A6),A0
        MOVE.W    (A0),-sbVert(A6)              ; the first row of dstRect, also if it is above the part to draw
        MOVE.W    left(A0),D1
        SUB.W     bounds+left(A3),D1
        MOVEQ     #$F,D6
        AND.W     D1,D6                         ; D6 = shift, 0-15
        MOVE.W    -sbMinRect+top(A6),D0         ; but the address is that of the first row to draw
        SUB.W     bounds+top(A3),D0
        MULU.W    rowBytes(A3),D0
        MOVEA.L   (A3),A0
        ADDA.L    D0,A0
        ASR.W     #4,D1
        ADDA.W    D1,A0
        ADDA.W    D1,A0
        MOVE.L    A0,-sbDstAddr(A6)
        ; The loop for the rows adds the destination height to sbVError for each source row, and
        ; subtracts the source height for each destination row. This makes the correct ratio without
        ; a division. The start value of half a row gives rounded positions.
        MOVE.W    -sbDenom+v(A6),D0
        LSR.W     #1,D0
        NEG.W     D0
        MOVE.W    D0,-sbVError(A6)
        ; Get a source row. The read is the same as in CopyMask: 2 longs, 2 bytes apart, and a
        ; shift, give 32 dots.
INITONE_Stretch.nextSrc:
        MOVEA.L   -sbSrcAddr(A6),A0
        CMPA.L    -sbSrcLimit(A6),A0
        BCC.W     INITONE_Stretch.done          ; after the last source row
        MOVEA.L   -sbSrcBuf(A6),A1
        MOVE.W    -sbSrcLongs(A6),D1
INITONE_Stretch.copySrc:
        MOVE.L    -2(A0),D0
        LSR.L     D5,D0                         ; low word = dots 0-15
        MOVE.W    D0,(A1)+
        MOVE.L    (A0)+,D0
        LSR.L     D5,D0                         ; low word = dots 16-31
        MOVE.W    D0,(A1)+
        DBF       D1,INITONE_Stretch.copySrc
        MOVE.L    -sbSrcRow(A6),D2
        ADD.L     D2,-sbSrcAddr(A6)             ; the next row
        MOVE.W    -sbNumer+v(A6),D0
        ADD.W     D0,-sbVError(A6)
        BGT.S     INITONE_Stretch.stretchRow    ; this row is sufficient for the next destination row
        ; The image becomes smaller. Add more source rows with OR, until it is time for a
        ; destination row.
INITONE_Stretch.mergeSrc:
        MOVEA.L   -sbSrcAddr(A6),A0
        CMPA.L    -sbSrcLimit(A6),A0
        BCC.S     INITONE_Stretch.stretchRow    ; no more source rows
        MOVEA.L   -sbSrcBuf(A6),A1
        MOVE.W    -sbSrcLongs(A6),D1
INITONE_Stretch.orSrc:
        MOVE.L    -2(A0),D0
        LSR.L     D5,D0
        OR.W      D0,(A1)+
        MOVE.L    (A0)+,D0
        LSR.L     D5,D0
        OR.W      D0,(A1)+
        DBF       D1,INITONE_Stretch.orSrc
        ADD.L     D2,-sbSrcAddr(A6)
        MOVE.W    -sbNumer+v(A6),D0
        ADD.W     D0,-sbVError(A6)
        BLE.S     INITONE_Stretch.mergeSrc
        ; Make the row wider or narrower: from sbSrcBuf to sbDstBuf, with the loop that SetupStretch
        ; selected.
INITONE_Stretch.stretchRow:
        MOVEA.L   -sbSrcBuf(A6),A0
        MOVEA.L   -sbDstBuf(A6),A1
        MOVE.W    -sbDstLongs(A6),D0
        LSL.W     #2,D0
        LEA       4(A1,D0.W),A2                 ; A2 = end of the destination buffer
        MOVE.W    -sbFraction(A6),D4            ; D4 = ratio
        MOVEA.L   -sbRatioCase(A6),A3
        ; D0 is here 4 * sbDstLongs. The loops ONE_5, Double and TRIPLE get an incorrect first byte
        ; if this is 256 or more. See Double.
        JSR       (A3)
        ; Write the row to the destination, and again for each next row that the same source row
        ; covers.
INITONE_Stretch.nextDst:
        MOVE.W    -sbVert(A6),D0
        CMP.W     -sbMinRect+top(A6),D0
        BLT.S     INITONE_Stretch.noDraw        ; above the part to draw
        BSR.W     SEEKMASK_Stretch              ; the mask for this row
        MOVEA.L   -sbDstBuf(A6),A3              ; A3 = the stretched row
        MOVEA.L   -sbDstAddr(A6),A4             ; A4 = the destination
        MOVEA.L   -sbMaskBuf(A6),A2             ; A2 = the mask
        MOVE.W    -sbBufSize(A6),D2
        MOVEA.L   -sbModeCase(A6),A0            ; the loop for the mode. It comes back to sbNextRow
sbModeJump:
        JMP       (A0)
sbNextRow:
        MOVE.L    -sbDstRow(A6),D0
        ADD.L     D0,-sbDstAddr(A6)
INITONE_Stretch.noDraw:
        ADDQ.W    #1,-sbVert(A6)
        MOVE.W    -sbVert(A6),D0
        CMP.W     -sbMinRect+bottom(A6),D0
        BEQ.S     INITONE_Stretch.done          ; the last row is complete
        MOVE.W    -sbDenom+v(A6),D0
        SUB.W     D0,-sbVError(A6)
        BGE.S     INITONE_Stretch.nextDst       ; the same source row again
        BRA.W     INITONE_Stretch.nextSrc       ; get one more source row
INITONE_Stretch.done:
        JSR       ShowCursor(PC)                ; cancels the ShieldCursor
sbGoHome:
        MOVEA.L   -sbSaveStk(A6),SP             ; removes the buffers too
        MOVEM.L   (SP)+,D0-D7/A1-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$1E,SP                       ; remove the arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SEEKMASK_Stretch                                                                          $017B3E
;
; Makes the mask row of StretchBits correct for the current destination row. In the mask, a 1 is a
; dot that can change. There is one part for each combination of regions that are not rectangles. If
; no region changed after the last row, the mask stays as it is.
;
; After this routine come the 4 copy loops of StretchBits.
;
; In:    A6.L  frame of StretchBits
; Out:   the mask row at sbMaskBuf
; Uses:  D0, D1, A0-A3
; Apple: QuickDraw 1984: Stretch.a:494-616
;---------------------------------------------------------------------------------------------------
SEEKMASK_Stretch:
        MOVE.W    -sbVert(A6),D0
        MOVE.W    -sbRectFlag(A6),D1            ; 0 to 14, an even number: also the offset in the table
        MOVE.W    SEEKMASK_Stretch.cases(PC,D1.W),D1
sbSeekJump:
        JMP       SEEKMASK_Stretch.cases(PC,D1.W)
SEEKMASK_Stretch.cases:
        DC.W    sbMaskDone-SEEKMASK_Stretch.cases ; all are rectangles: the mask is always correct
        DC.W    sbMaskA-SEEKMASK_Stretch.cases  ; A
        DC.W    sbMaskB-SEEKMASK_Stretch.cases  ; B
        DC.W    sbMaskAB-SEEKMASK_Stretch.cases ; A and B
        DC.W    sbMaskC-SEEKMASK_Stretch.cases  ; C
        DC.W    sbMaskAC-SEEKMASK_Stretch.cases ; A and C
        DC.W    sbMaskBC-SEEKMASK_Stretch.cases ; B and C
        DC.W    sbMaskABC-SEEKMASK_Stretch.cases ; all 3
sbMaskA:
        ; One region. SeekRgn writes directly into the mask row, not into the buffer that InitRgn
        ; made for the region.
        LEA       -sbStateA(A6),A1
        BRA.S     SEEKMASK_Stretch.oneRgn
sbMaskB:
        LEA       -sbStateB(A6),A1
        BRA.S     SEEKMASK_Stretch.oneRgn
sbMaskC:
        LEA       -sbStateC(A6),A1
SEEKMASK_Stretch.oneRgn:
        MOVE.L    -sbMaskBuf(A6),scanBuf(A1)
        JMP       SeekRgn(PC)
sbMaskAB:
        ; 2 regions. Each has its own row buffer, and the mask is the AND of the two. SeekRgn gives
        ; D1 = 0 if the buffer did not change.
        LEA       -sbStateA(A6),A1
        JSR       SeekRgn(PC)
        MOVE.W    D1,-(SP)                      ; did A change?
        LEA       -sbStateB(A6),A1
        JSR       SeekRgn(PC)
        OR.W      (SP)+,D1
        BEQ.S     sbMaskDone                    ; no change in the two: the mask is correct
        MOVEA.L   -sbStateA+scanBuf(A6),A0
        MOVEA.L   -sbStateB+scanBuf(A6),A1
        BRA.S     SEEKMASK_Stretch.and2
sbMaskAC:
        LEA       -sbStateA(A6),A1
        JSR       SeekRgn(PC)
        MOVE.W    D1,-(SP)
        LEA       -sbStateC(A6),A1
        JSR       SeekRgn(PC)
        OR.W      (SP)+,D1
        BEQ.S     sbMaskDone
        MOVEA.L   -sbStateA+scanBuf(A6),A0
        MOVEA.L   -sbStateC+scanBuf(A6),A1
        BRA.S     SEEKMASK_Stretch.and2
sbMaskBC:
        LEA       -sbStateB(A6),A1
        JSR       SeekRgn(PC)
        MOVE.W    D1,-(SP)
        LEA       -sbStateC(A6),A1
        JSR       SeekRgn(PC)
        OR.W      (SP)+,D1
        BEQ.S     sbMaskDone
        MOVEA.L   -sbStateB+scanBuf(A6),A0
        MOVEA.L   -sbStateC+scanBuf(A6),A1
SEEKMASK_Stretch.and2:
        MOVEA.L   -sbMaskBuf(A6),A2
        MOVE.W    -sbBufSize(A6),D1
SEEKMASK_Stretch.and2Long:
        MOVE.L    (A0)+,D0
        AND.L     (A1)+,D0
        MOVE.L    D0,(A2)+
        DBF       D1,SEEKMASK_Stretch.and2Long
sbMaskDone:
        RTS
sbMaskABC:
        ; 3 regions.
        LEA       -sbStateA(A6),A1
        JSR       SeekRgn(PC)
        MOVE.W    D1,-(SP)
        LEA       -sbStateB(A6),A1
        JSR       SeekRgn(PC)
        OR.W      D1,(SP)                       ; did A or B change?
        LEA       -sbStateC(A6),A1
        JSR       SeekRgn(PC)
        OR.W      (SP)+,D1
        BEQ.S     SEEKMASK_Stretch.and3Done     ; no change
        MOVEA.L   -sbStateA+scanBuf(A6),A0
        MOVEA.L   -sbStateB+scanBuf(A6),A1
        MOVEA.L   -sbStateC+scanBuf(A6),A2
        MOVEA.L   -sbMaskBuf(A6),A3
        MOVE.W    -sbBufSize(A6),D1
SEEKMASK_Stretch.and3Long:
        MOVE.L    (A0)+,D0
        AND.L     (A1)+,D0
        AND.L     (A2)+,D0
        MOVE.L    D0,(A3)+
        DBF       D1,SEEKMASK_Stretch.and3Long
SEEKMASK_Stretch.and3Done:
        RTS
sbCopyLoop:
        ; The copy loops. A3 = the stretched row, A4 = the destination, A2 = the mask, D2 = longs -
        ; 1, D6 = shift, D7 = -1 to invert the source. Each loop makes a long from 2 reads that are
        ; 2 bytes apart, as CopyMask does.
        ; Modes 0 and 4: copy. The mask selects between the source and the old dots.
        MOVE.L    -2(A3),D0
        LSR.L     D6,D0
        SWAP      D0
        MOVE.L    (A3)+,D1
        LSR.L     D6,D1
        MOVE.W    D1,D0                         ; D0 = 32 dots of the source
        EOR.L     D7,D0
        MOVE.L    (A2)+,D1
        AND.L     D1,D0                         ; source dots that go in
        NOT.L     D1
        AND.L     (A4),D1                       ; old dots that stay
        OR.L      D1,D0
        MOVE.L    D0,(A4)+
        DBF       D2,sbCopyLoop
        BRA.W     sbNextRow
sbOrLoop:
        ; Modes 1 and 5: OR.
        MOVE.L    -2(A3),D0
        LSR.L     D6,D0
        SWAP      D0
        MOVE.L    (A3)+,D1
        LSR.L     D6,D1
        MOVE.W    D1,D0
        EOR.L     D7,D0
        AND.L     (A2)+,D0                      ; only where the mask is 1
        OR.L      D0,(A4)+
        DBF       D2,sbOrLoop
        BRA.W     sbNextRow
sbXorLoop:
        ; Modes 2 and 6: XOR.
        MOVE.L    -2(A3),D0
        LSR.L     D6,D0
        SWAP      D0
        MOVE.L    (A3)+,D1
        LSR.L     D6,D1
        MOVE.W    D1,D0
        EOR.L     D7,D0
        AND.L     (A2)+,D0
        EOR.L     D0,(A4)+
        DBF       D2,sbXorLoop
        BRA.W     sbNextRow
sbBicLoop:
        ; Modes 3 and 7: clear the dots that are 1 in the source.
        MOVE.L    -2(A3),D0
        LSR.L     D6,D0
        SWAP      D0
        MOVE.L    (A3)+,D1
        LSR.L     D6,D1
        MOVE.W    D1,D0
        EOR.L     D7,D0
        AND.L     (A2)+,D0
        NOT.L     D0                            ; 0 = a dot to clear
        AND.L     D0,(A4)+
        DBF       D2,sbBicLoop
        BRA.W     sbNextRow
sbModeTable:
        ; The distance of each copy loop from this table, as a byte without a sign. The loops come
        ; before the table, thus StretchBits subtracts the distance.
        DC.B    sbModeTable-sbCopyLoop          ; modes 0 and 4
        DC.B    sbModeTable-sbOrLoop            ; modes 1 and 5
        DC.B    sbModeTable-sbXorLoop           ; modes 2 and 6
        DC.B    sbModeTable-sbBicLoop           ; modes 3 and 7

;---------------------------------------------------------------------------------------------------
; SetupStretch                                                                              $017CAA
;
; Selects the loop that makes a row of dots wider or less wide. There are fast loops for the usual
; ratios, and 2 slow loops that do one dot at a time for all other ratios.
;
; In:    D0.W  width of the destination
;        D1.W  width of the source
; Out:   A0.L  address of the loop
;        D0.W  ratio for the loop: the smaller width / the larger width, as a fraction of 65536. For
;        EIGHTS: destination width / source width
; Uses:  D0, D1, D3, D4, A0. The call of _FixRatio does not change the others.
; Apple: QuickDraw 1984: Stretch.a:717-808
;
; Each loop has the same interface: A0 = source row, A1 = destination row, A2 = end of the
; destination row, D4.W = ratio. Each loop writes at least one group, and stops when A1 is at the
; end or after it.
;---------------------------------------------------------------------------------------------------
SetupStretch:
        LEA       StretchDone(PC),A0            ; for a width that is not positive
        TST.W     D0
        BLE.W     SetupStretch.found
        TST.W     D1
        BLE.W     SetupStretch.found
        LEA       StretchCopy(PC),A0
        CMP.W     D1,D0                         ; the same width: only the heights are different
        BEQ.W     SetupStretch.found
        BLT.S     SetupStretch.lessWide         ; the image becomes less wide
        ; Wider. D0 = source width / destination width. FixRatio does not round, thus 2/3 is $AAAA.
        MOVE.W    D0,D3
        MOVE.W    D1,D4
        CLR.L     -(SP)
        MOVE.W    D1,-(SP)                      ; numer
        MOVE.W    D0,-(SP)                      ; denom
        _FixRatio
        MOVE.L    (SP)+,D0
        LEA       Double(PC),A0                 ; 1/2
        CMPI.W    #-$8000,D0
        BEQ.S     SetupStretch.found
        LEA       QUAD(PC),A0                   ; 1/4
        CMPI.W    #$4000,D0
        BEQ.S     SetupStretch.found
        LEA       Eight(PC),A0                  ; 1/8
        CMPI.W    #$2000,D0
        BEQ.S     SetupStretch.found
        LEA       SIXTEEN(PC),A0                ; 1/16
        CMPI.W    #$1000,D0
        BEQ.S     SetupStretch.found
        LEA       ONE_5(PC),A0                  ; 2/3
        CMPI.W    #$AAAA,D0
        BEQ.S     SetupStretch.found
        LEA       TRIPLE(PC),A0                 ; 1/3
        CMPI.W    #$5555,D0
        BEQ.S     SetupStretch.found
        LEA       SIX(PC),A0                    ; 1/6
        CMPI.W    #$2AAA,D0
        BEQ.S     SetupStretch.found
        ; Is the factor a multiple of 8? DIVU gives the remainder in the high word and the quotient
        ; in the low word. One AND tests the remainder and the 3 low bits of the quotient.
        EXT.L     D3
        DIVU.W    D4,D3
        MOVE.W    D3,D1                         ; the factor
        ANDI.L    #$FFFF0007,D3
        BNE.S     SetupStretch.general          ; not a multiple of 8
        MOVE.W    D1,D0                         ; this loop gets the factor, not a fraction
        LEA       EIGHTS(PC),A0
        RTS
SetupStretch.general:
        LEA       StretchAny(PC),A0
SetupStretch.found:
        RTS
        ; Less wide. D0 = destination width / source width.
SetupStretch.lessWide:
        CLR.L     -(SP)
        MOVE.W    D0,-(SP)                      ; numer
        MOVE.W    D1,-(SP)                      ; denom
        _FixRatio
        MOVE.L    (SP)+,D0
        LEA       Half(PC),A0                   ; 1/2
        CMPI.W    #-$8000,D0
        BEQ.S     SetupStretch.found
        LEA       QRTR(PC),A0                   ; 1/4
        CMPI.W    #$4000,D0
        BEQ.S     SetupStretch.found
        LEA       THREE4(PC),A0                 ; 3/4
        CMPI.W    #$C000,D0
        BEQ.S     SetupStretch.found
        LEA       SHRINK(PC),A0                 ; all other ratios
        BRA.S     SetupStretch.found

;---------------------------------------------------------------------------------------------------
; StretchCopy                                                                               $017D64
;
; Copies a row and does not change its width. StretchBits uses it if only the height changes.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
; Out:   none
; Uses:  A0, A1
; Name:  ours
; Apple: QuickDraw 1984: Stretch.a:816-820 (there the local label ONE)
;
;---------------------------------------------------------------------------------------------------
StretchCopy:
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        CMPA.L    A2,A1
        BCS.S     StretchCopy
        RTS

;---------------------------------------------------------------------------------------------------
; THREE4                                                                                    $017D6E
;
; Makes a row less wide, to 3/4. Of each 4 dots, the first and the last stay. The 2 in the middle
; become one dot, black if one of them is black.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
; Out:   none
; Uses:  D0-D3, A0, A1
; Apple: QuickDraw 1984: Stretch.a:827-846
;---------------------------------------------------------------------------------------------------
THREE4:
        MOVEQ     #3,D3
        ROR.L     #2,D3                         ; D3 = $C0000000
        CLR.L     -(SP)                         ; space for a long
THREE4.nextLong:
        MOVE.L    (A0)+,D0
        MOVEQ     #7,D2                         ; 8 groups of 4 dots
THREE4.group:
        ADD.L     D0,D0                         ; the first dot to the X flag
        ADDX.L    D1,D1                         ; and from there into the result
        ; An OR of 2 bits by addition: if one of the 2 highest bits is 1, the sum with $C0000000 has
        ; a carry. The sum makes these 2 bits wrong, but they are not necessary after this.
        ADD.L     D3,D0
        ADDX.L    D1,D1
        LSL.L     #3,D0                         ; the last bit that leaves D0 is the fourth dot
        ADDX.L    D1,D1
        DBF       D2,THREE4.group
        MOVE.L    D1,(SP)                       ; write 3 bytes. A1 can be odd
        MOVE.B    1(SP),(A1)+
        MOVE.B    2(SP),(A1)+
        MOVE.B    3(SP),(A1)+
        CMPA.L    A2,A1
        BCS.S     THREE4.nextLong
        ADDQ.W    #4,SP
        RTS

;---------------------------------------------------------------------------------------------------
; Half                                                                                      $017D9E
;
; Makes a row less wide, to 1/2. 2 dots become one, black if one of them is black. Thus thin black
; lines stay.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
; Out:   none
; Uses:  D0-D3, A0, A1
; Apple: QuickDraw 1984: Stretch.a:853-867
;---------------------------------------------------------------------------------------------------
Half:
        MOVEQ     #3,D3
        ROR.L     #2,D3                         ; D3 = $C0000000
Half.nextLong:
        MOVE.L    (A0)+,D0
        MOVEQ     #7,D2                         ; 8 groups of 4 dots
Half.group:
        ADD.L     D3,D0                         ; carry = OR of the 2 highest bits, see THREE4
        ADDX.W    D1,D1                         ; here .W and below .L. The result is the same, because only the low word goes out
        LSL.L     #2,D0
        ADD.L     D3,D0
        ADDX.L    D1,D1
        LSL.L     #2,D0
        DBF       D2,Half.group
        MOVE.W    D1,(A1)+                      ; 32 dots became 16
        CMPA.L    A2,A1
        BCS.S     Half.nextLong
        RTS

;---------------------------------------------------------------------------------------------------
; QRTR                                                                                      $017DBE
;
; Makes a row less wide, to 1/4. 4 dots become one, black if one of them is black.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
; Out:   none
; Uses:  D0-D3, A0, A1
; Apple: QuickDraw 1984: Stretch.a:874-884
;---------------------------------------------------------------------------------------------------
QRTR:
        MOVE.L    #$F0000000,D3
QRTR.nextLong:
        MOVE.L    (A0)+,D0
        MOVEQ     #7,D2                         ; 8 groups of 4 dots
QRTR.group:
        ADD.L     D3,D0                         ; carry = OR of the 4 highest bits, see THREE4
        ADDX.L    D1,D1
        LSL.L     #4,D0
        DBF       D2,QRTR.group
        MOVE.B    D1,(A1)+                      ; 32 dots became 8
        CMPA.L    A2,A1
        BCS.S     QRTR.nextLong
        RTS

;---------------------------------------------------------------------------------------------------
; ONE_5                                                                                     $017DDA
;
; Makes a row wider, by 1.5. Of each 2 dots, the second one becomes 2 dots. A table changes 4 dots
; into 6, and 2 source bytes become 3 bytes.
;
; This loop has the same fault as Double. The high byte of D0 must be 0 at the start.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw 1984: Stretch.a:891-921
;---------------------------------------------------------------------------------------------------
ONE_5:
        MOVE.B    (A0)+,D0
        MOVE.W    D0,D1
        LSR.B     #4,D1                         ; the left 4 dots
        MOVE.B    ONE_5.table(PC,D1.W),D2
        LSL.L     #6,D2                         ; 6 dots, at the top of the byte. Move them up, out of the way of the next 6
        ANDI.W    #$F,D0                        ; the right 4 dots
        MOVE.B    ONE_5.table(PC,D0.W),D2
        LSL.L     #6,D2
        MOVE.B    (A0)+,D0                      ; the second byte
        MOVE.W    D0,D1
        LSR.B     #4,D1
        MOVE.B    ONE_5.table(PC,D1.W),D2
        LSL.L     #6,D2
        ANDI.W    #$F,D0
        MOVE.B    ONE_5.table(PC,D0.W),D2
        LSR.L     #2,D2                         ; 24 dots, in the 3 low bytes of D2
        SWAP      D2
        MOVE.B    D2,(A1)+                      ; bits 16-23
        SWAP      D2
        MOVE.W    D2,D1
        ROR.W     #8,D1
        MOVE.B    D1,(A1)+                      ; bits 8-15
        MOVE.B    D2,(A1)+                      ; bits 0-7
        CMPA.L    A2,A1
        BCS.S     ONE_5
        RTS
ONE_5.table:
        DC.B    $00,$0C,$10,$1C                 ; 4 dots abcd become abbcdd, in the 6 high bits. Here ab = 00
        DC.B    $60,$6C,$70,$7C                 ; ab = 01
        DC.B    $80,$8C,$90,$9C                 ; ab = 10
        DC.B    $E0,$EC,$F0,$FC                 ; ab = 11

;---------------------------------------------------------------------------------------------------
; Double                                                                                    $017E2A
;
; Makes a row wider, by 2. A table changes 4 dots into 8.
;
; There is a bug: the code uses D0.W as an index, but reads only its low byte. The high byte must be
; 0 at the start. StretchBits calls with D0 = 4 * sbDstLongs. This is 256 or more if the destination
; is wider than 2048 dots. Then the first 4 dots of each row come from an incorrect address. After
; that, the ANDI clears the high byte. A system patch clears D0 first (AllB&WQDPatch.a:589-600).
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
;        D0.W  must be less than 256
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw 1984: Stretch.a:928-941
;---------------------------------------------------------------------------------------------------
Double:
        MOVE.B    (A0)+,D0
        MOVE.W    D0,D1
        LSR.B     #4,D1                         ; the left 4 dots. The high byte of D1 stays
        MOVE.B    Double.table(PC,D1.W),(A1)+
        ANDI.W    #$F,D0                        ; the right 4 dots
        MOVE.B    Double.table(PC,D0.W),(A1)+
        CMPA.L    A2,A1
        BCS.S     Double
        RTS
Double.table:
        DC.B    $00,$03,$0C,$0F                 ; each dot 2 times: left dots 00
        DC.B    $30,$33,$3C,$3F                 ; 01
        DC.B    $C0,$C3,$CC,$CF                 ; 10
        DC.B    $F0,$F3,$FC,$FF                 ; 11

;---------------------------------------------------------------------------------------------------
; TRIPLE                                                                                    $017E52
;
; Makes a row wider, by 3. A source byte becomes 3 bytes, each from a different table. The dots at
; the limits between the bytes are in 2 tables.
;
; This loop has the same fault as Double, but only for the first byte that it writes in each row.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
;        D0.W  must be less than 256
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw 1984: Stretch.a:948-969
;---------------------------------------------------------------------------------------------------
TRIPLE:
        MOVE.B    (A0)+,D0
        MOVE.W    D0,D1
        MOVE.W    D0,D2
        LSR.B     #5,D2                         ; dots 0-2
        MOVE.B    TRIPLE.leftTable(PC,D2.W),(A1)+
        LSR.B     #2,D1
        ANDI.W    #$F,D1                        ; dots 2-5
        MOVE.B    TRIPLE.midTable(PC,D1.W),(A1)+
        ANDI.W    #7,D0                         ; dots 5-7
        MOVE.B    TRIPLE.rightTable(PC,D0.W),(A1)+
        CMPA.L    A2,A1
        BCS.S     TRIPLE
        RTS
TRIPLE.leftTable:
        DC.B    $00,$03,$1C,$1F                 ; dots abc become aaabbbcc. Here a = 0
        DC.B    $E0,$E3,$FC,$FF                 ; a = 1
TRIPLE.midTable:
        DC.B    $00,$01,$0E,$0F                 ; dots cdef become cdddeeef. Here cd = 00
        DC.B    $70,$71,$7E,$7F                 ; cd = 01
        DC.B    $80,$81,$8E,$8F                 ; cd = 10
        DC.B    $F0,$F1,$FE,$FF                 ; cd = 11
TRIPLE.rightTable:
        DC.B    $00,$07,$38,$3F                 ; dots fgh become ffggghhh. Here f = 0
        DC.B    $C0,$C7,$F8,$FF                 ; f = 1

;---------------------------------------------------------------------------------------------------
; QUAD                                                                                      $017E96
;
; Makes a row wider, by 4. A table changes 4 dots into a word.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw 1984: Stretch.a:977-992
;---------------------------------------------------------------------------------------------------
QUAD:
        MOVE.B    (A0)+,D0
        MOVE.W    D0,D1
        ANDI.W    #$F0,D1
        LSR.W     #3,D1                         ; the left 4 dots * 2
        MOVE.W    QUAD.table(PC,D1.W),(A1)+
        ANDI.W    #$F,D0
        ADD.W     D0,D0                         ; the right 4 dots * 2
        MOVE.W    QUAD.table(PC,D0.W),(A1)+
        CMPA.L    A2,A1
        BCS.S     QUAD
        RTS
QUAD.table:
        DC.W    $0000,$000F,$00F0,$00FF         ; each dot 4 times: left dots 00
        DC.W    $0F00,$0F0F,$0FF0,$0FFF         ; 01
        DC.W    $F000,$F00F,$F0F0,$F0FF         ; 10
        DC.W    $FF00,$FF0F,$FFF0,$FFFF         ; 11

;---------------------------------------------------------------------------------------------------
; SIX                                                                                       $017ED4
;
; Makes a row wider, by 6. A source byte becomes 3 words, each from a different table, in the same
; way as TRIPLE.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw 1984: Stretch.a:998-1022
;---------------------------------------------------------------------------------------------------
SIX:
        MOVE.B    (A0)+,D0
        MOVE.W    D0,D1
        ANDI.W    #$E0,D1
        LSR.B     #4,D1                         ; dots 0-2, * 2
        MOVE.W    SIX.leftTable(PC,D1.W),(A1)+
        MOVE.W    D0,D1
        ANDI.W    #$3C,D1
        LSR.B     #1,D1                         ; dots 2-5, * 2
        MOVE.W    SIX.midTable(PC,D1.W),(A1)+
        MOVE.W    D0,D1
        ANDI.W    #7,D1
        ADD.W     D1,D1                         ; dots 5-7, * 2
        MOVE.W    SIX.rightTable(PC,D1.W),(A1)+
        CMPA.L    A2,A1
        BCS.S     SIX
        RTS
SIX.leftTable:
        DC.W    $0000,$000F,$03F0,$03FF         ; dots abc: a 6 times, b 6 times, c 4 times. Here a = 0
        DC.W    $FC00,$FC0F,$FFF0,$FFFF         ; a = 1
SIX.midTable:
        DC.W    $0000,$0003,$00FC,$00FF         ; dots cdef: c 2 times, d 6 times, e 6 times, f 2 times. Here cd = 00
        DC.W    $3F00,$3F03,$3FFC,$3FFF         ; cd = 01
        DC.W    $C000,$C003,$C0FC,$C0FF         ; cd = 10
        DC.W    $FF00,$FF03,$FFFC,$FFFF         ; cd = 11
SIX.rightTable:
        DC.W    $0000,$003F,$0FC0,$0FFF         ; dots fgh: f 4 times, g 6 times, h 6 times. Here f = 0
        DC.W    $F000,$F03F,$FFC0,$FFFF         ; f = 1

;---------------------------------------------------------------------------------------------------
; Eight                                                                                     $017F40
;
; Makes a row wider, by 8. A table changes 4 dots into a long. Each dot becomes a byte.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw 1984: Stretch.a:1030-1045
;---------------------------------------------------------------------------------------------------
Eight:
        MOVE.B    (A0)+,D0
        MOVE.W    D0,D1
        ANDI.W    #$F0,D1
        LSR.W     #2,D1                         ; the left 4 dots * 4
        MOVE.L    Eight.table(PC,D1.W),(A1)+
        ANDI.W    #$F,D0
        LSL.W     #2,D0                         ; the right 4 dots * 4
        MOVE.L    Eight.table(PC,D0.W),(A1)+
        CMPA.L    A2,A1
        BCS.S     Eight
        RTS
Eight.table:
        DC.L    $00000000,$000000FF,$0000FF00,$0000FFFF ; each dot 8 times: left dots 00
        DC.L    $00FF0000,$00FF00FF,$00FFFF00,$00FFFFFF ; 01
        DC.L    $FF000000,$FF0000FF,$FF00FF00,$FF00FFFF ; 10
        DC.L    $FFFF0000,$FFFF00FF,$FFFFFF00,$FFFFFFFF ; 11

;---------------------------------------------------------------------------------------------------
; SIXTEEN                                                                                   $017F9E
;
; Makes a row wider, by 16. Each dot becomes a word.
;
; D0 has the source dots, and after them a 1 as an end mark. If a shift gives a carry and D0 becomes
; 0, the bit was the mark, and D0 is empty. The loops EIGHTS, SHRINK and StretchAny use the same
; method. With it, a bit counter is not necessary.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw 1984: Stretch.a:1052-1067
;---------------------------------------------------------------------------------------------------
SIXTEEN:
        MOVEQ     #-1,D1                        ; black
        MOVE.W    #$8000,D0                     ; only the mark: D0 is empty
SIXTEEN.nextDot:
        ADD.W     D0,D0
        BCC.S     SIXTEEN.white                 ; a white dot
        BNE.S     SIXTEEN.black                 ; a black dot
        ; D0 is empty. The MOVE does not change the X flag, which has the mark. ADDX puts the mark
        ; in at the right, and the first new dot goes out at the left.
        MOVE.W    (A0)+,D0
        ADDX.W    D0,D0
        BCS.S     SIXTEEN.black
SIXTEEN.white:
        CLR.W     (A1)+
        CMPA.L    A2,A1
        BCS.S     SIXTEEN.nextDot
        RTS
SIXTEEN.black:
        MOVE.W    D1,(A1)+
        CMPA.L    A2,A1
        BCS.S     SIXTEEN.nextDot
        RTS

;---------------------------------------------------------------------------------------------------
; EIGHTS                                                                                    $017FC0
;
; Makes a row wider by a multiple of 8, for example 24 or 32. Each dot becomes some bytes of $00 or
; $FF.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
;        D4.W  the factor
; Out:   none
; Uses:  D0-D2, D4, A0, A1
; Apple: QuickDraw 1984: Stretch.a:1074-1087
;---------------------------------------------------------------------------------------------------
EIGHTS:
        LSR.W     #3,D4
        SUBQ.W    #1,D4                         ; bytes for a dot, minus 1
        MOVE.W    #$8000,D0                     ; only the mark: D0 is empty, see SIXTEEN
EIGHTS.nextDot:
        ADD.W     D0,D0
        BNE.S     EIGHTS.haveDot                ; the carry is a dot
        MOVE.W    (A0)+,D0
        ADDX.W    D0,D0                         ; the carry is the first dot of the new word
EIGHTS.haveDot:
        SCS       D1                            ; $FF for a black dot
        MOVE.W    D4,D2
EIGHTS.nextByte:
        MOVE.B    D1,(A1)+
        CMPA.L    A2,A1
        ; This loop stops only after the end, not at the end as the other loops. It writes 1 byte
        ; too many, into the longs that StretchBits adds to the buffer.
        DBHI      D2,EIGHTS.nextByte            ; until the dot or the row is complete
        BLS.S     EIGHTS.nextDot                ; DBHI does not change the condition codes: the row is not complete
        BRA.S     StretchDone

;---------------------------------------------------------------------------------------------------
; SHRINK                                                                                    $017FE0
;
; Makes a row less wide, for all ratios that have no special loop. The loop reads one source dot at
; a time and adds the ratio to D3. When this gives a carry, the destination dot is complete. It is
; black if one of its source dots is black.
;
; There is a fault. FixRatio removes the last part of the fraction, thus the ratio can be too small.
; The last destination dot then also gets source dots to the right of the source rectangle. An
; example is a row of 190 dots that becomes 1 dot: a black dot at position 190 makes it black. For a
; source of 512 dots or less, this occurs only if the row becomes 69 times smaller or more. At most
; 3 dots come in.
;
; The loop always calculates all dots of the last long. Thus it can read many bytes after the end of
; the source row. For a row of 3935 dots that becomes 1 dot, it reads 15892 bytes too many.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
;        D4.W  destination width / source width, * 65536
; Out:   none
; Uses:  D0-D3, A0, A1
; Apple: QuickDraw 1984: Stretch.a:1095-1117
;---------------------------------------------------------------------------------------------------
SHRINK:
        CLR.W     D1                            ; D1 = the destination word
        MOVE.W    #$8000,D0                     ; only the mark: D0 is empty, see SIXTEEN
        MOVE.W    D0,D2                         ; D2 = the current destination dot, from the left
        MOVE.W    D4,D3
        LSR.W     #1,D3                         ; start at half a dot
SHRINK.nextDot:
        ADD.W     D0,D0
        BCC.S     SHRINK.white                  ; white
        BNE.S     SHRINK.black                  ; black
        MOVE.W    (A0)+,D0
        ADDX.W    D0,D0                         ; the first dot of the new word
        BCC.S     SHRINK.white
SHRINK.black:
        OR.W      D2,D1
SHRINK.white:
        ADD.W     D4,D3
        BCC.S     SHRINK.nextDot                ; the same destination dot
        ROR.W     #1,D2                         ; the next one
        BCC.S     SHRINK.nextDot                ; the word is not full
        MOVE.W    D1,(A1)+
        CLR.W     D1
        CMPA.L    A2,A1
        BCS.S     SHRINK.nextDot
        RTS

;---------------------------------------------------------------------------------------------------
; StretchAny                                                                                $01800C
;
; Makes a row wider, for all ratios that have no special loop. The loop writes one destination dot
; at a time and adds the ratio to D3. A carry tells it to read the next source dot. There is one
; loop for black dots and one for white dots, thus it does not test the color again for each dot.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
;        D4.W  source width / destination width, * 65536
; Out:   none
; Uses:  D0-D3, A0, A1
; Name:  ours
; Apple: QuickDraw 1984: Stretch.a:1125-1159 (there the local label STRETCH)
;---------------------------------------------------------------------------------------------------
StretchAny:
        CLR.W     D1                            ; D1 = the destination word
        MOVE.W    #$8000,D0                     ; only the mark: D0 is empty, see SIXTEEN
        MOVE.W    D0,D2                         ; D2 = the current destination dot, from the left
        MOVE.W    D4,D3
        LSR.W     #1,D3                         ; start at half a dot
StretchAny.nextSrc:
        ADD.W     D0,D0
        BCC.S     StretchAny.white              ; white
        BNE.S     StretchAny.black              ; black
        MOVE.W    (A0)+,D0
        ADDX.W    D0,D0                         ; the first dot of the new word
        BCC.S     StretchAny.white
        BRA.S     StretchAny.black
StretchAny.blackNext:
        ADD.W     D4,D3
        BCS.S     StretchAny.nextSrc            ; this source dot is complete
StretchAny.black:
        OR.W      D2,D1
        ROR.W     #1,D2
        BCC.S     StretchAny.blackNext          ; the word is not full
        MOVE.W    D1,(A1)+
        CLR.W     D1
        CMPA.L    A2,A1
        BCS.S     StretchAny.blackNext
        RTS
StretchAny.whiteNext:
        ADD.W     D4,D3
        BCS.S     StretchAny.nextSrc            ; this source dot is complete
StretchAny.white:
        ROR.W     #1,D2
        BCC.S     StretchAny.whiteNext          ; the word is not full
        MOVE.W    D1,(A1)+
        CLR.W     D1
        CMPA.L    A2,A1
        BCS.S     StretchAny.whiteNext          ; if not, continue into the RTS of StretchDone

;---------------------------------------------------------------------------------------------------
; StretchDone                                                                               $01804A
;
; An RTS. SetupStretch gives this address as the loop if a width is 0 or negative. The stretched row
; then stays white. It is also the exit of EIGHTS and StretchAny.
;
; In:    none
; Out:   none
; Uses:  none
; Name:  ours
; Apple: QuickDraw 1984: Stretch.a:1159 (there the local label DONE)
;
;---------------------------------------------------------------------------------------------------
StretchDone:
        RTS
