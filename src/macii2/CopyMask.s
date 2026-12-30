; CopyMask.s
; Copies the pixels of a bitmap for which a second bitmap, the mask, has a 1
; $024B36-$024BA8
;
; The start of StdBits.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; CopyMask                                                                                  $024B36
;
; Copies the pixels of a bitmap for which a second bitmap, the mask, has a 1. The other pixels of
; the destination do not change. DEVLOOP and StretchBits do the work, thus the copy can change the
; size, the depth and the colors.
;
; PROCEDURE CopyMask(srcBits, maskBits, dstBits: BitMap; srcRect, maskRect, dstRect: Rect)
;
; If the destination is the bitmap of the current port, the copy also clips to clipRgn and visRgn.
; The routine does not use the bitsProc of the port, thus a picture does not record the copy.
;
; In:    24(SP).L  address of the source: a BitMap, a PixMap, or the bits field of a color port
;        20(SP).L  address of the mask, a BitMap
;        16(SP).L  address of the destination, as the source
;        12(SP).L  address of the source rectangle
;        8(SP).L   address of the mask rectangle
;        4(SP).L   address of the destination rectangle
; Out:   HiliteMode  bit 7 = 1: no highlight for the next call
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/BitMaps.a:1620-1690
;---------------------------------------------------------------------------------------------------
CopyMask:
        LINK.W    A6,#0
        MOVEM.L   D3-D7/A2-A4,-(SP)
        ; The registers for CMDEVLOOP: A1 the destination, D0 the mask, D1 its rectangle, D2 and D3
        ; the 2 clip regions.
        MOVEA.L   cmDstBits(A6),A1
        MOVE.L    cmMaskBits(A6),D0
        MOVE.L    cmMaskRect(A6),D1
        MOVEA.L   (A5),A4                       ; A4 = the QuickDraw globals
        MOVEA.L   (A4),A3                       ; A3 = thePort
        MOVE.L    wideOpen(A4),D2               ; no limit
        MOVE.L    D2,D3
        MOVE.L    cmSrcBits(A6),-(SP)
        MOVE.L    cmSrcRect(A6),-(SP)
        MOVE.L    cmDstRect(A6),-(SP)
        CLR.W     -(SP)                         ; srcCopy
        MOVE.L    D2,-(SP)                      ; no third region
        ; Is the destination the bitmap of the current port? BITSTOMAP and PORTTOMAP change only A0.
        MOVEA.L   cmDstBits(A6),A0
        JSR       ([$1A04.W,ZA0,ZA0.W])         ; trap $AB01: BITSTOMAP
        MOVEA.L   A0,A1
        MOVE.L    A3,D4
        BEQ.S     CopyMask.NOTPORT              ; no current port
        BTST      #0,D4
        BNE.S     CopyMask.NOTPORT              ; an odd address is not a port
        MOVEA.L   D4,A0
        JSR       ([$1A5C.W,ZA0,ZA0.W])         ; trap $AB17: PORTTOMAP
        MOVE.L    baseAddr(A0),D4
        CMP.L     baseAddr(A1),D4
        BNE.S     CopyMask.NOTPORT              ; a different bitmap
        MOVE.L    bounds(A0),D4                 ; the top left of the bounds
        CMP.L     bounds(A1),D4
        BNE.S     CopyMask.NOTPORT              ; a different bitmap
        MOVE.L    clipRgn(A3),D2
        MOVE.L    visRgn(A3),D3
CopyMask.NOTPORT:
        JSR       CMDEVLOOP(PC)                 ; also for the port itself
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        RTD       #$18
