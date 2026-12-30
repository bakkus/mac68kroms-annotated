; GETMAXDEVICE.s
; The trap _GetMaxDevice: finds the active screen with the most bits for each pixel that a rectangle
; touches
; $01949E-$0194FA
;
; The start of BLOCKHEAD.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GETMAXDEVICE                                                                              $01949E
;
; The trap _GetMaxDevice: finds the active screen with the most bits for each pixel that a rectangle
; touches. If 2 screens are the same, the first one of the list is the result.
;
; FUNCTION GetMaxDevice(globalRect: Rect): GDHandle
;
; In:    4(SP).L  the address of the rectangle, in global coordinates
; Out:   (SP).L  the handle of the device, 0 = no active screen has a part of the rectangle
; Uses:  D0, A0
; Apple: QuickDraw/GDevice.a:1458-1506
; Doc:   Inside Macintosh V-125
;---------------------------------------------------------------------------------------------------
GETMAXDEVICE:
        LINK.W    A6,#-8
        MOVEM.L   D3/A3,-(SP)
        CLR.L     gmdResult(A6)                 ; no device
        MOVEQ     #0,D3                         ; D3 = the largest depth
        MOVEA.L   DeviceList,A3                 ; A3 = the device
GETMAXDEVICE.NEXTGD:
        MOVEA.L   (A3),A0
        TST.W     gdFlags(A0)                   ; bit 15 is screenActive
        BPL.S     GETMAXDEVICE.SKIPGD           ; not active
        CLR.B     -(SP)                         ; space for the result
        MOVE.L    gmdRect(A6),-(SP)
        PEA       gdRect(A0)
        PEA       gmdSect(A6)
        JSR       ([$10A8.W,ZA0,ZA0.W])         ; _SectRect
        TST.B     (SP)+
        BEQ.S     GETMAXDEVICE.SKIPGD           ; no common part
        MOVEA.L   (A3),A0
        MOVEA.L   gdPMap(A0),A0
        MOVEA.L   (A0),A0
        MOVE.W    pmPixelSize(A0),D0
        CMP.W     D3,D0
        BLE.S     GETMAXDEVICE.SKIPGD           ; not more than the best one
        MOVE.W    D0,D3
        MOVE.L    A3,gmdResult(A6)
GETMAXDEVICE.SKIPGD:
        MOVEA.L   (A3),A0
        MOVE.L    gdNextGD(A0),D0
        MOVEA.L   D0,A3
        BNE.S     GETMAXDEVICE.NEXTGD           ; MOVEA did not change the condition codes
        MOVEM.L   (SP)+,D3/A3
        UNLK      A6
        RTD       #4
