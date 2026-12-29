; CMDEVLOOP.s
; Calls DEVLOOP for CopyMask
; $024BA8-$024BCA
;
; The start of StdBits.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; CMDEVLOOP                                                                                 $024BA8
;
; Calls DEVLOOP for CopyMask. It gets the arguments of StdBits and makes the frame of StdBits, with
; the mask in it.
;
; In:    18 bytes of arguments, as StdBits
;        A1.L  address of the destination
;        D0.L  address of the bitmap of the mask
;        D1.L  address of its rectangle
;        D2.L  the first clip region
;        D3.L  the second clip region
;        A3.L  the port
; Out:   HiliteMode  bit 7 = 1: no highlight for the next call
; Uses:  D0-D2, D5-D7, A0-A2, A4
; Apple: QuickDraw/BitMaps.a:1772-1838
;---------------------------------------------------------------------------------------------------
CMDEVLOOP:
        LINK.W    A6,#-bdlMaskRect
        MOVE.L    A1,-bdlDstBits(A6)
        MOVE.L    D0,-bdlMaskBits(A6)
        MOVE.L    D1,-bdlMaskRect(A6)
        MOVE.L    D2,-bdlRgnA(A6)
        MOVE.L    D3,-bdlRgnB(A6)
        JSR       DEVLOOP(PC)
        UNLK      A6
        RTD       #$12
