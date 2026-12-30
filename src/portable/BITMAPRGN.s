; BITMAPRGN.s
; The trap _BitMapToRegion: makes a region from a bitmap
; $023B1C-$023DC2
;
; The start of StdPoly.s tells what a region is.
;
; BITMAPRGN makes a region from a bitmap, without a buffer for the points. It compares each row with
; the row above and writes the differences directly into the region. It takes 4 pixels at a time and
; has a small routine for each of the 16 patterns (BMRHandler).
;
; FAULTS. BITMAPRGN has faults.

;---------------------------------------------------------------------------------------------------
; BITMAPRGN                                                                                 $023B1C
;
; Trap _BitMapToRegion. Makes a region from the pixels with the value 1 in a bitmap. The region can
; also be empty: if the bounds are empty, or if no pixel is 1.
;
; A row of a region only has the places where the row is different from the row above. Thus the
; routine keeps the row above and makes the exclusive OR. BMRDiff gives the 32 bits of a long to a
; state machine (BMRHandler), 4 at a time. The state machine writes an inversion point at each change
; from 0 to 1 and from 1 to 0. D6 tells if the last bit was 1. After the last row, the routine does
; one more row of zeros, which ends the region.
;
; Before each row, the block of the region gets space for the largest possible number of points.
;
; There is a fault after an error in this last row, for example if the region becomes larger than
; 32767 bytes. The routine then does not dispose of the row of zeros (bmrZeroRow), and the block
; stays in the heap.
;
; FUNCTION BitMapToRegion(region: RgnHandle; bMap: BitMap): OSErr
;
; In:    8(SP).L  the region, a handle that NewRgn made
;        4(SP).L  address of the bitmap
; Out:   12(SP).W  0, or an error: rgnTooBigErr, or the one of the Memory Manager
;        region  the new region. It is empty after an error
; Uses:  D0-D2, A0, A1
; Map:   BITMAPRGN
; Apple: QuickDraw/Classic/Regions.m.a:1246-1809
;---------------------------------------------------------------------------------------------------
BITMAPRGN:
        LINK.W    A6,#-bmrMaxAdd
        MOVEM.L   D3-D7/A2-A5,-(SP)
        CLR.L     -bmrLastRow(A6)
        CLR.W     bmrResult(A6)                 ; no error until now
        MOVEA.L   bmrRegion(A6),A0
        MOVEA.L   (A0),A2
        MOVEQ     #0,D0
        MOVE.W    rgnSize(A2),D0
        MOVE.L    D0,-bmrSize(A6)               ; the size of the block, as a long
        MOVEA.L   bmrMap(A6),A1
        MOVE.W    rowBytes(A1),D0
        MOVE.W    rowBytes(A1),-bmrRowBytes(A6)
        MOVE.L    bounds(A1),D2                 ; D2 = top and left
        MOVE.W    bounds+right(A1),D0
        SUB.W     D2,D0                         ; D0 = width in pixels
        BLE.W     BMREmptyOut                   ; no pixels: an empty region
        ; A row can add 2 bytes for each pixel, v and an end mark, and the end mark of the region.
        ; The code doubles this. Apple's source gives no reason for the double size.
        EXT.L     D0
        MOVE.L    D0,D4
        ADD.L     D4,D4
        ADDQ.L    #6,D4                         ; v and 2 end marks
        ADD.L     D4,D4
        MOVE.L    D4,-bmrMaxAdd(A6)
        ; Count the longs of a row, and make the mask for the last one.
        MOVEQ     #$20,D7                       ; 32 pixels are a long
        DIVU.W    D7,D0
        MOVE.L    D0,D3
        SWAP      D3                            ; D3 = pixels in the last long, 0 = all
        MOVEQ     #-1,D1
        TST.W     D3
        BEQ.S     BITMAPRGN.haveMask
        ADDQ.W    #1,D0                         ; one long more
        SUB.W     D3,D7
        ASL.L     D7,D1                         ; the pixels after the bounds are 0
BITMAPRGN.haveMask:
        MOVE.L    D1,-bmrRightMask(A6)
        EXT.L     D0
        MOVE.L    D0,-bmrRowLongs(A6)
        ASL.L     #2,D0                         ; 4 bytes for each long
        _NewHandleClear                         ; the row above the first row: all zero
        BNE.W     BMRBadEmpty                   ; no memory
        MOVE.L    A0,-bmrLastRow(A6)
        MOVE.L    D2,D3
        SWAP      D3                            ; D3 = v of the first row
        MOVE.W    bounds+bottom(A1),D0
        SUB.W     D3,D0
        BLE.W     BMREmptyOut                   ; no rows: an empty region
        MOVE.W    D0,-bmrLines(A6)
        MOVEA.L   baseAddr(A1),A4               ; A4 = address of the row
        MOVE.W    #rgnData,D7                   ; D7 = size of the region: only the header
BMRHScramLine:
        MOVEA.L   bmrRegion(A6),A2              ; again after each change of the size
        MOVEA.L   (A2),A2
BMRLineLoop:
        LEA       0(A2,D7.W),A5                 ; A5 = the position for the next word
        MOVE.L    -bmrSize(A6),D1
        SUB.W     D7,D1                         ; D1 = free bytes in the block
        CMP.L     -bmrMaxAdd(A6),D1
        BGE.S     BITMAPRGN.haveSpace           ; sufficient for one more row
        MOVE.L    -bmrSize(A6),D0
        ADD.L     -bmrMaxAdd(A6),D0
        MOVE.L    D0,-bmrSize(A6)
        MOVEA.L   bmrRegion(A6),A0
        _SetHandleSize
        BNE.W     BMRBadEmpty                   ; no memory
        BRA.S     BMRHScramLine
        ; One row. Nothing here moves memory: A2, A3 and A5 stay correct.
BITMAPRGN.haveSpace:
        MOVE.W    D2,D4                         ; D4 = h of the next pixel
        MOVEQ     #0,D6                         ; the last bit was 0
        MOVEA.L   A4,A1                         ; A1 = the next long of the bitmap
        MOVE.L    -bmrRowLongs(A6),D5           ; D5 = longs that remain
        MOVEA.L   -bmrLastRow(A6),A3
        MOVEA.L   (A3),A3                       ; A3 = the same long in the row above
        MOVE.W    D3,D0                         ; v of the row
        BSR.W     OutputRgnWord
        MOVE.W    D7,-bmrStart(A6)
        BRA.W     NextBMRLong
BMRLongLoop:
        MOVE.L    (A1)+,D0
BMRLastLEntry:
        MOVE.L    (A3),D1
        EOR.L     D0,D1                         ; the differences from the row above
        BNE.W     BMRDiff
        TST.B     D6                            ; no difference: did the last long end with 1?
        BEQ.S     BITMAPRGN.nextPixels
        MOVE.W    D4,(A5)+                      ; yes: the end of the inner part is here
        MOVEQ     #0,D6
BITMAPRGN.nextPixels:
        ADDI.W    #$20,D4
        ADDQ.W    #4,A3
        BRA.W     NextBMRLong
BMRState1:
        ; The state machine. D4 = h of the 4 pixels, and goes up by 4. Each routine writes the
        ; inversion points for its 4 pixels. If the last pixel is 1, D6 changes. If D6 is on, the
        ; caller inverts the 4 pixels. Thus the routines only know the case that the pixel before is
        ; 0.
        ADDQ.W    #3,D4                         ; 0001
State1Common:
        MOVE.W    D4,(A5)+                      ; the last pixel is a change
        ADDQ.W    #1,D4
TogStateDone:
        NOT.B     D6
        RTS
BMRState2:
        ADDQ.W    #2,D4                         ; 0010
        MOVE.W    D4,(A5)+
Gen1BumpBy1:
        BSR.S     Gen1InvPoint
BumpBy1:
        ADDQ.W    #1,D4
        RTS
BMRState3:
        ADDQ.W    #2,D4                         ; 0011
        MOVE.W    D4,(A5)+
        ADDQ.W    #2,D4
        BRA.S     TogStateDone

;---------------------------------------------------------------------------------------------------
; BMRState4                                                                                 $023C2A
;
; Writes the inversion points for the pixels 0100. The entries after it do the same for 0101, 0110
; and 0111. If the last pixel is 1, they also invert D6.
;
; In:    D4.W  h of the first pixel
;        A5.L  the position for the next word
; Out:   D4.W  4 more
;        A5.L  after the new points
; Uses:  D4, A5
; Name:  Apple, Regions.m.a:1473
; Apple: QuickDraw/Classic/Regions.m.a:1472-1500
;---------------------------------------------------------------------------------------------------
BMRState4:
        BSR.S     Gen1InvPoint                  ; from 0 to 1
        BSR.S     Gen1InvPoint                  ; from 1 to 0
BumpBy2:
        ADDQ.W    #2,D4
        RTS
BMRState5:
        BSR.S     BMRState4                     ; 0101: as 0100, and then a change at the last pixel
        SUBQ.W    #1,D4
        BRA.S     State1Common
BMRState6:
        BSR.S     Gen1InvPoint                  ; 0110
        ADDQ.W    #1,D4
        BRA.S     Gen1BumpBy1
BMRState7:
        BSR.S     Gen1InvPoint                  ; 0111
        ADDQ.W    #3,D4
        BRA.S     TogStateDone

;---------------------------------------------------------------------------------------------------
; Gen1InvPoint                                                                              $023C44
;
; Goes 1 pixel to the right and writes an inversion point there. The entries after it write the
; points for the pixels 1000, 1001, 1010 and 1011. If the last pixel is 1, they also invert D6.
;
; In:    D4.W  h of a pixel
;        A5.L  the position for the next word
; Out:   D4.W  1 more, after the entries for 4 pixels 4 more
;        A5.L  after the new points
; Uses:  D4, A5
; Name:  Apple, Regions.m.a:1503
; Apple: QuickDraw/Classic/Regions.m.a:1503-1539
;---------------------------------------------------------------------------------------------------
Gen1InvPoint:
        ADDQ.W    #1,D4
        MOVE.W    D4,(A5)+
        RTS
BMRState8:
        MOVE.W    D4,(A5)+                      ; 1000
        BSR.S     Gen1InvPoint
        ADDQ.W    #3,D4
        RTS
BMRState9:
        MOVE.W    D4,(A5)+                      ; 1001
        BSR.S     Gen1InvPoint
        ADDQ.W    #2,D4
        BRA.S     State1Common
BMRState10:
        MOVE.W    D4,(A5)+                      ; 1010: the most points, 4
        BSR.S     Gen1InvPoint
        BSR.S     Gen1InvPoint
        BRA.S     Gen1BumpBy1
BMRState11:
        MOVE.W    D4,(A5)+                      ; 1011
        BSR.S     Gen1InvPoint
        BSR.S     Gen1InvPoint
        ADDQ.W    #2,D4
        BRA.S     TogStateDone

;---------------------------------------------------------------------------------------------------
; BMRState12                                                                                $023C6C
;
; Writes the inversion points for the pixels 1100. The entries after it do the same for 1101 and
; 1110. The one for 1101 also inverts D6.
;
; In:    D4.W  h of the first pixel
;        A5.L  the position for the next word
; Out:   D4.W  4 more
;        A5.L  after the new points
; Uses:  D4, A5
; Name:  Apple, Regions.m.a:1543
; Apple: QuickDraw/Classic/Regions.m.a:1543-1561
;---------------------------------------------------------------------------------------------------
BMRState12:
        MOVE.W    D4,(A5)+
        ADDQ.W    #2,D4
        MOVE.W    D4,(A5)+
        BRA.S     BumpBy2
BMRState13:
        BSR.S     BMRState12                    ; 1101: as 1100, and then a change at the last pixel
        SUBQ.W    #1,D4
        BRA.S     State1Common
BMRState14:
        MOVE.W    D4,(A5)+                      ; 1110
        ADDQ.W    #3,D4
        MOVE.W    D4,(A5)+
        BRA.S     BumpBy1

;---------------------------------------------------------------------------------------------------
; BMRHandler                                                                                $023C82
;
; The jump table of the state machine for 4 pixels. The caller jumps to BMRHandler + 2 * the 4 bits.
; Bit 3 is the pixel at the left. For 1111 the code goes on into BMRState15.
;
; Name:  Apple, Regions.m.a:1566
;---------------------------------------------------------------------------------------------------
BMRHandler:
        BRA.S     BMRState0                     ; 0000

;---------------------------------------------------------------------------------------------------
; BMRJump1                                                                                  $023C84
;
; The entry for the pixels 0001.
;
; Name:  ours, in BMRHandler of Apple, Regions.m.a:1566
;---------------------------------------------------------------------------------------------------
BMRJump1:
        BRA.S     BMRState1                     ; 0001

;---------------------------------------------------------------------------------------------------
; BMRJump2                                                                                  $023C86
;
; The entry for the pixels 0010.
;
; Name:  ours, in BMRHandler of Apple, Regions.m.a:1566
;---------------------------------------------------------------------------------------------------
BMRJump2:
        BRA.S     BMRState2                     ; 0010

;---------------------------------------------------------------------------------------------------
; BMRJump3                                                                                  $023C88
;
; The entry for the pixels 0011.
;
; Name:  ours, in BMRHandler of Apple, Regions.m.a:1566
;---------------------------------------------------------------------------------------------------
BMRJump3:
        BRA.S     BMRState3                     ; 0011

;---------------------------------------------------------------------------------------------------
; BMRJump4                                                                                  $023C8A
;
; The entry for the pixels 0100.
;
; Name:  ours, in BMRHandler of Apple, Regions.m.a:1566
;---------------------------------------------------------------------------------------------------
BMRJump4:
        BRA.S     BMRState4                     ; 0100

;---------------------------------------------------------------------------------------------------
; BMRJump5                                                                                  $023C8C
;
; The entry for the pixels 0101.
;
; Name:  ours, in BMRHandler of Apple, Regions.m.a:1566
;---------------------------------------------------------------------------------------------------
BMRJump5:
        BRA.S     BMRState5                     ; 0101

;---------------------------------------------------------------------------------------------------
; BMRJump6                                                                                  $023C8E
;
; The entry for the pixels 0110.
;
; Name:  ours, in BMRHandler of Apple, Regions.m.a:1566
;---------------------------------------------------------------------------------------------------
BMRJump6:
        BRA.S     BMRState6                     ; 0110

;---------------------------------------------------------------------------------------------------
; BMRJump7                                                                                  $023C90
;
; The entry for the pixels 0111.
;
; Name:  ours, in BMRHandler of Apple, Regions.m.a:1566
;---------------------------------------------------------------------------------------------------
BMRJump7:
        BRA.S     BMRState7                     ; 0111

;---------------------------------------------------------------------------------------------------
; BMRJump8                                                                                  $023C92
;
; The entry for the pixels 1000.
;
; Name:  ours, in BMRHandler of Apple, Regions.m.a:1566
;---------------------------------------------------------------------------------------------------
BMRJump8:
        BRA.S     BMRState8                     ; 1000

;---------------------------------------------------------------------------------------------------
; BMRJump9                                                                                  $023C94
;
; The entry for the pixels 1001.
;
; Name:  ours, in BMRHandler of Apple, Regions.m.a:1566
;---------------------------------------------------------------------------------------------------
BMRJump9:
        BRA.S     BMRState9                     ; 1001

;---------------------------------------------------------------------------------------------------
; BMRJump10                                                                                 $023C96
;
; The entry for the pixels 1010.
;
; Name:  ours, in BMRHandler of Apple, Regions.m.a:1566
;---------------------------------------------------------------------------------------------------
BMRJump10:
        BRA.S     BMRState10                    ; 1010

;---------------------------------------------------------------------------------------------------
; BMRJump11                                                                                 $023C98
;
; The entry for the pixels 1011.
;
; Name:  ours, in BMRHandler of Apple, Regions.m.a:1566
;---------------------------------------------------------------------------------------------------
BMRJump11:
        BRA.S     BMRState11                    ; 1011

;---------------------------------------------------------------------------------------------------
; BMRJump12                                                                                 $023C9A
;
; The entry for the pixels 1100.
;
; Name:  ours, in BMRHandler of Apple, Regions.m.a:1566
;---------------------------------------------------------------------------------------------------
BMRJump12:
        BRA.S     BMRState12                    ; 1100

;---------------------------------------------------------------------------------------------------
; BMRJump13                                                                                 $023C9C
;
; The entry for the pixels 1101.
;
; Name:  ours, in BMRHandler of Apple, Regions.m.a:1566
;---------------------------------------------------------------------------------------------------
BMRJump13:
        BRA.S     BMRState13                    ; 1101

;---------------------------------------------------------------------------------------------------
; BMRJump14                                                                                 $023C9E
;
; The entry for the pixels 1110.
;
; Name:  ours, in BMRHandler of Apple, Regions.m.a:1566
;---------------------------------------------------------------------------------------------------
BMRJump14:
        BRA.S     BMRState14                    ; 1110

;---------------------------------------------------------------------------------------------------
; BMRState15                                                                                $023CA0
;
; Writes the inversion point for the pixels 1111. BMRState0 is for 0000: no point.
;
; The code after the RTS is the next part of BITMAPRGN. BMRDiff does a long that is different
; from the row above. NextBMRLong does the end of a row, and the row of zeros after the last row.
;
; In:    D4.W  h of the first pixel
;        A5.L  the position for the next word
; Out:   D4.W  4 more
;        D6    inverted for 1111
;        A5.L  after the new point
; Uses:  D4, D6, A5
; Name:  Apple, Regions.m.a:1588
; Apple: QuickDraw/Classic/Regions.m.a:1588-1705
;---------------------------------------------------------------------------------------------------
BMRState15:
        MOVE.W    D4,(A5)+
        NOT.B     D6
BMRState0:
        ADDQ.W    #4,D4
        RTS
BMRDiff:
        MOVE.L    D0,(A3)+                      ; for the next row
        ; Give the 32 differences to the state machine, 4 at a time.
        MOVEQ     #3,D7                         ; 4 bytes
        MOVEQ     #0,D0                         ; the index of the jump is a word, and the code writes only its low byte
BMRState15.BMRByteLoop:
        ROL.L     #8,D1
        TST.B     D1
        BNE.S     BMRState15.BMRNibble
        TST.B     D6                            ; no change in 8 pixels: is the last bit 0?
        BNE.S     BMRState15.BMRNibble          ; no: the state machine must invert the bits
        ADDQ.W    #8,D4                         ; yes: go on without the state machine
        BRA.S     BMRState15.BMRNextByte
        ; The last long of a row comes here: remove the pixels after the bounds.
BMRState15.BMRLastLong:
        MOVE.L    (A1),D0
        AND.L     -bmrRightMask(A6),D0
        BRA.W     BMRLastLEntry
BMRState15.BMRNibble:
        MOVE.B    D1,D0
        EOR.B     D6,D0                         ; the opposite if the last bit is 1
        LSR.B     #4,D0                         ; the 4 pixels to the left
        ADD.W     D0,D0                         ; 2 bytes for each jump
        JSR       BMRHandler(PC,D0.W)
        MOVE.B    D1,D0
        EOR.B     D6,D0
        ANDI.W    #$F,D0                        ; the 4 pixels to the right
        ADD.W     D0,D0
        JSR       BMRHandler(PC,D0.W)
BMRState15.BMRNextByte:
        DBF       D7,BMRState15.BMRByteLoop
NextBMRLong:
        SUBQ.W    #1,D5
        BGT.W     BMRLongLoop
        BEQ.S     BMRState15.BMRLastLong        ; the last long of the row
        ; The end of a row. D7 = the new size of the region.
        MOVE.W    A5,D7
        SUB.W     A2,D7
        CMP.W     -bmrStart(A6),D7
        BEQ.S     BMRState15.BMRNoLine          ; no inversion points: remove the v of this row
        BLT.W     BMR32KErr                     ; the size is now negative: more than 32767 bytes
        TST.B     D6
        BEQ.S     BMRState15.endRow
        MOVE.W    D4,(A5)+                      ; the inner part ends at the right side
        ADDQ.W    #2,D7
BMRState15.endRow:
        BSR.S     OutputLastRgnWord
BMRState15.BMREOL2:
        ADDQ.W    #1,D3                         ; v of the next row
        MOVE.W    D2,D4
        ADDA.W    -bmrRowBytes(A6),A4
        SUBQ.W    #1,-bmrLines(A6)
        BGT.W     BMRLineLoop
        BLT.S     BMRFinis                      ; -1: the row of zeros is done
        ; 0: all rows are done. Do one more row of zeros, which ends all inner parts.
        MOVE.L    -bmrRowLongs(A6),D0
        ASL.L     #2,D0
        _NewHandleClear
        BNE.S     BMRBadEmpty
        MOVE.L    A0,-bmrZeroRow(A6)
        ; A fault: this block has no lock. If BMRHScramLine makes the region larger, the block can
        ;          move, and A4 then has the old address.
        MOVEA.L   (A0),A4
        BRA.W     BMRHScramLine
BMRState15.BMRNoLine:
        SUBQ.L    #2,A5
        SUBQ.W    #2,D7
        BRA.S     BMRState15.BMREOL2

;---------------------------------------------------------------------------------------------------
; OutputLastRgnWord                                                                         $023D30
;
; Writes the end mark of a row, or of the region. It goes on into OutputRgnWord.
;
; In:    A5.L  the position for the word
;        D7.W  size of the region
; Out:   as for OutputRgnWord
; Uses:  D0, D7, A5
; Name:  Apple, Regions.m.a:1709
; Apple: QuickDraw/Classic/Regions.m.a:1709-1710
;---------------------------------------------------------------------------------------------------
OutputLastRgnWord:
        MOVE.W    #$7FFF,D0

;---------------------------------------------------------------------------------------------------
; OutputRgnWord                                                                             $023D34
;
; Writes a word at the end of the region.
;
; The code after the RTS is the last part of BITMAPRGN. BMRFinis writes the end mark of the region
; and looks for the smallest rectangle that has all points. BMR32KErr, BMRBadEmpty and BMREmptyOut
; are for errors and for an empty region.
;
; In:    D0.W  the word
;        A5.L  the position for the word
;        D7.W  size of the region
; Out:   A5.L  2 more
;        D7.W  2 more
;        N     set: the region is larger than 32767 bytes
; Uses:  D7, A5
; Name:  Apple, Regions.m.a:1715
; Apple: QuickDraw/Classic/Regions.m.a:1715-1811
;---------------------------------------------------------------------------------------------------
OutputRgnWord:
        MOVE.W    D0,(A5)+
        ADDQ.W    #2,D7
        RTS
BMRFinis:
        MOVEA.L   -bmrZeroRow(A6),A0
        _DisposHandle
        CMPI.W    #rgnData,D7
        BEQ.S     BMREmptyOut                   ; no points: an empty region
        BSR.S     OutputLastRgnWord             ; the end mark of the region
        BMI.S     BMR32KErr
        ; Find the rectangle around all points. D1 = smallest h, D2 = largest h, D3 = first v.
        LEA       rgnData(A2),A0
        MOVE.W    #$7FFF,D4
        MOVE.W    D4,D1
        MOVE.W    #-$8000,D2
        MOVE.W    (A0),D3
        BRA.S     OutputRgnWord.BMRPackStart
OutputRgnWord.BMRPackY:
        MOVEA.L   A0,A1                         ; A1 = 2 after the v of this row
        CMP.W     (A0)+,D1                      ; the first point of a row is the one at its left end
        BLE.S     OutputRgnWord.toEnd
        MOVE.W    -2(A0),D1
OutputRgnWord.toEnd:
        CMP.W     (A0)+,D4                      ; look for the end mark
        BNE.S     OutputRgnWord.toEnd
        CMP.W     -4(A0),D2                     ; the point before the end mark is the one at the right end
        BGE.S     OutputRgnWord.BMRPackStart
        MOVE.W    -4(A0),D2
OutputRgnWord.BMRPackStart:
        MOVE.W    (A0)+,D0                      ; the next v, or the end mark of the region
        CMP.W     D4,D0
        BNE.S     OutputRgnWord.BMRPackY
        SWAP      D3                            ; top in the high word, left in the low word
        MOVE.W    D1,D3
        MOVE.W    -2(A1),D4                     ; the last v is the bottom
        SWAP      D4
        MOVE.W    D2,D4                         ; D4 = bottom and right
        CMPI.W    #$1C,D7                       ; 28 bytes: 2 rows with 2 points, a rectangle
        BEQ.S     OutputRgnWord.BMRRect
        BRA.S     OutputRgnWord.BMROut
BMR32KErr:
        MOVE.W    #rgnTooBigErr,D0
BMRBadEmpty:
        MOVE.W    D0,bmrResult(A6)              ; D0 = the error
BMREmptyOut:
        ; Make the region empty: the rectangle 0, 0, 0, 0.
        MOVEA.L   bmrRegion(A6),A0
        MOVEA.L   (A0),A2
        MOVEQ     #0,D3
        MOVEQ     #0,D4
OutputRgnWord.BMRRect:
        MOVEQ     #rgnData,D7                   ; only the header, without the points
        ; Write the header, and cut the block to the correct size.
OutputRgnWord.BMROut:
        MOVE.W    D7,(A2)+                      ; rgnSize
        MOVE.L    D3,(A2)+
        MOVE.L    D4,(A2)
        MOVE.L    D7,D0
        MOVEA.L   bmrRegion(A6),A0
        _SetHandleSize
        MOVEA.L   -bmrLastRow(A6),A0
        _DisposHandle                           ; also for a handle of 0: the routine ignores the error
        MOVEM.L   (SP)+,D3-D7/A2-A5
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP                         ; remove the arguments
        JMP       (A0)
