; CopyMask.s
; Copies the dots of a bitmap through a mask bitmap
;
; The start of CopyBits.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; CopyMask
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
