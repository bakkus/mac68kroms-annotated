; PutRect.s
; Adds the 4 corners of a rectangle to the points of an open region
; $01D6A0-$01D6F8
;
; The start of StdRect.s also tells about this file.
;
; FAULTS. PutRect has a fault.

;---------------------------------------------------------------------------------------------------
; PutRect                                                                                   $01D6A0
;
; Adds the 4 corners of a rectangle to the points of an open region. The corners are the inversion
; points of the rectangle.
;
; BLE compares the sizes as signed words. When the new index is more than 32767 and the size is not,
; the block does not become larger. When the size is more than 32767 and the new index is not, each
; call adds 1024 to the size. After at most 32 such calls, the size word becomes small again, and
; SetHSize makes the block small. Also, ADDA.W extends the sign of the index: from 32768, the points
; go before the start of the block. Thus the points can go out of the block.
;
; PROCEDURE PutRect(r: Rect; bufHandle: Handle; VAR index, size: INTEGER)
;
; In:    16(SP).L  address of the rectangle
;        12(SP).L  the handle of the points
;        8(SP).L  address of a word: the number of bytes in use
;        4(SP).L  address of a word: the size of the block
; Out:   the points in the block, and the 2 words
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Rects.m.a:622-683
;---------------------------------------------------------------------------------------------------
PutRect:
        LINK.W    A6,#0
        MOVEA.L   prtIndex(A6),A0
        MOVEA.L   prtSize(A6),A1
        MOVEQ     #16,D0                        ; 4 points
        ADD.W     (A0),D0
        CMP.W     (A1),D0                       ; is the block large enough?
        BLE.S     PutRect.SIZEOK
        ADDI.W    #1024,(A1)                    ; no: add space for 256 points
        ; SetHSize does not use D3 and A2. QuickDraw of 1984 has the same save (Rects.a:648).
        ; NewRgn, CopyRgn and SetRectRgn also save these 2 registers around such a call. Thus an
        ; older version of these routines possibly changed them.
        MOVEM.L   D3/A2,-(SP)
        MOVE.L    prtBuf(A6),-(SP)
        MOVE.W    (A1),-(SP)
        JSR       SetHSize(PC)
        MOVEM.L   (SP)+,D3/A2
        MOVEA.L   prtIndex(A6),A0
PutRect.SIZEOK:
        MOVEA.L   prtBuf(A6),A1
        MOVEA.L   (A1),A1
        ADDA.W    (A0),A1                       ; extends the sign of the index
        ADDI.W    #16,(A0)                      ; the new number of bytes in use
        MOVEA.L   prtRect(A6),A0
        MOVE.L    topLeft(A0),(A1)+             ; top, left
        MOVE.W    top(A0),(A1)+                 ; top
        MOVE.W    right(A0),(A1)+               ; right
        MOVE.W    bottom(A0),(A1)+              ; bottom
        MOVE.W    left(A0),(A1)+                ; left
        MOVE.L    botRight(A0),(A1)+            ; bottom, right
        UNLK      A6
        RTD       #$10
