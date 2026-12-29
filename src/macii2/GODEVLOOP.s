; GODEVLOOP.s
; Calls DEVLOOP for CopyBits
; $024B08-$024B36
;
; The start of StdBits.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GODEVLOOP                                                                                 $024B08
;
; Calls DEVLOOP for CopyBits, if the screen is the source or the destination but the current port is
; not the destination. It gets the arguments of StdBits and makes the frame of StdBits. But it does
; not record a picture, and it does not clip to the port.
;
; In:    18 bytes of arguments, as StdBits
;        A1.L  address of the destination
;        A3.L  the port
;        A4.L  the QuickDraw globals
; Out:   HiliteMode  bit 7 = 1: no highlight for the next call
; Uses:  D0-D2, A0-A2, A4
; Apple: QuickDraw/BitMaps.a:1535-1603
;---------------------------------------------------------------------------------------------------
GODEVLOOP:
        LINK.W    A6,#-bdlMaskRect
        MOVEM.L   D3-D7,-(SP)
        MOVE.L    A1,-bdlDstBits(A6)
        MOVE.L    wideOpen(A4),-bdlRgnA(A6)     ; no limit
        MOVE.L    wideOpen(A4),-bdlRgnB(A6)     ; no limit
        CLR.L     -bdlMaskBits(A6)              ; no mask
        CLR.L     -bdlMaskRect(A6)
        JSR       DEVLOOP(PC)
        MOVEM.L   (SP)+,D3-D7
        UNLK      A6
        RTD       #$12
