; ADDVIDDEVICE.s
; Makes a graphics device for one more video card, and puts it at the end of the device list
; $0009B0-$0009F6
;
; The start of InitVidGlobals.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; ADDVIDDEVICE                                                                              $0009B0
;
; Makes a graphics device for one more video card, and puts it at the end of the device list. If the
; list has a device for this driver, as for the main screen, the routine does nothing.
;
; In:    A0.L  a Slot Manager block (spBlock) with spSlot and spId of the video sResource
;        A1.L  the parameter block of _Open, with ioRefNum
; Out:   D0.L  0. The condition codes agree with it
; Uses:  D0
; Apple: OS/StartMgr/StartInit.a:4049-4098
;---------------------------------------------------------------------------------------------------
ADDVIDDEVICE:
        MOVEM.L   D1-D2/A0-A3,-(SP)
        MOVE.W    ioRefNum(A1),D1               ; the driver
        MOVE.L    DeviceList,D0
ADDVIDDEVICE.NextDev:
        MOVEA.L   D0,A2                         ; A2 = the handle of a device, A3 = its address
        MOVEA.L   (A2),A3
        CMP.W     gdRefNum(A3),D1
        BEQ.S     ADDVIDDEVICE.End              ; the list has this driver
        MOVE.L    gdNextGD(A3),D0
        BNE.S     ADDVIDDEVICE.NextDev
        CLR.L     -(SP)                         ; space for the result of _NewGDevice
        MOVE.W    ioRefNum(A1),-(SP)            ; argument: the driver
        BSR.W     GETDEFVIDMODE
        MOVE.L    D0,-(SP)                      ; argument: the video mode
        _NewGDevice
        MOVEA.L   (A2),A0                       ; A2 = the last device of the list
        MOVE.L    (SP),gdNextGD(A0)
        MOVEA.L   (SP),A0
        MOVEA.L   (A0),A0
        ORI.W     #$2000,gdFlags(A0)            ; screenDevice: it is a screen. The flag screenActive does not change here
        MOVEA.L   (SP)+,A0
        JSR       INITDEFGAMMA(PC)
ADDVIDDEVICE.End:
        MOVEM.L   (SP)+,D1-D2/A0-A3
        MOVEQ     #0,D0
        RTS
