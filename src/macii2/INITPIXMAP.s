; INITPIXMAP.s
; Copies the pixel map of the current device into a pixel map
; $01EB48-$01EB78
;
; The start of OPENCPORT.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; INITPIXMAP                                                                                $01EB48
;
; Copies the pixel map of the current device into a pixel map. The color table stays the one that
; the pixel map had, and its contents do not change. baseAddr is a copy too: the program puts the
; address of its own memory there.
;
; In:    4(SP).L  the handle of the PixMap
; Out:   the pixel map. The routine removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw/ColorAsm.a:551-579
;---------------------------------------------------------------------------------------------------
INITPIXMAP:
        MOVEA.L   TheGDevice,A0
        MOVEA.L   (A0),A0
        MOVEA.L   gdPMap(A0),A0
        MOVEA.L   (A0),A0                       ; A0 = the pixel map of the device
        MOVEA.L   4(SP),A1
        MOVEA.L   (A1),A1                       ; A1 = the pixel map of the caller
        MOVE.L    pmTable(A1),-(SP)             ; keep the color table and the address
        MOVE.L    A1,-(SP)
        MOVEQ     #$18,D0                       ; 25 words, the full record
INITPIXMAP.NXTWORD:
        MOVE.W    (A0)+,(A1)+
        DBF       D0,INITPIXMAP.NXTWORD
        MOVEA.L   (SP)+,A1
        MOVE.L    (SP)+,pmTable(A1)
        ORI.W     #PMFlag,pmRowBytes(A1)        ; this is a PixMap and no BitMap
        MOVE.L    (SP)+,(SP)
        RTS
