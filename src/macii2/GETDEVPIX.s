; GETDEVPIX.s
; Gives the pixel map of the current graphics device
; $0194FA-$019508
;
; The start of BLOCKHEAD.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GETDEVPIX                                                                                 $0194FA
;
; Gives the pixel map of the current graphics device.
;
; In:    TheGDevice  the device
; Out:   A0.L  the address of its pixel map.
; Uses:  A0
; Apple: QuickDraw/GDevice.a:1510-1521
;---------------------------------------------------------------------------------------------------
GETDEVPIX:
        MOVEA.L   TheGDevice,A0
        MOVEA.L   (A0),A0
        MOVEA.L   gdPMap(A0),A0
        MOVEA.L   (A0),A0
        RTS
