; INITVIDDEFLT.s
; Makes the graphics device of the main screen
; $000974-$0009B0
;
; The start of InitVidGlobals.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; INITVIDDEFLT                                                                              $000974
;
; Makes the graphics device of the main screen. The device becomes the first and only one of the
; list.
;
; In:    A0.L  a Slot Manager block (spBlock) with spSlot and spId of the video sResource
;        A1.L  the parameter block of _Open, with ioRefNum
; Out:   D0.L  0. The condition codes agree with it: no error is possible
;        TheGDevice, DeviceList, MainDevice, SrcDevice, CrsrDevice   the handle of the device
; Uses:  D0
; Apple: OS/StartMgr/StartInit.a:3743-3783
;---------------------------------------------------------------------------------------------------
INITVIDDEFLT:
        MOVEM.L   D1-D2/A0-A1,-(SP)
        CLR.L     -(SP)                         ; space for the result of _NewGDevice
        MOVE.W    ioRefNum(A1),-(SP)            ; argument: the driver
        BSR.W     GETDEFVIDMODE
        MOVE.L    D0,-(SP)                      ; argument: the video mode
        _NewGDevice
        MOVEA.L   (SP)+,A0
        MOVE.L    A0,TheGDevice
        MOVE.L    A0,DeviceList
        MOVE.L    A0,MainDevice
        MOVE.L    A0,SrcDevice                  ; the source of _CopyBits
        MOVE.L    A0,CrsrDevice                 ; the device with the cursor
        MOVEA.L   (A0),A1
        ; The flags screenActive, screenDevice, allInit and mainScreen: the device is in use, it is
        ; a screen, its data are complete, and it is the main screen.
        ORI.W     #$B800,gdFlags(A1)
        JSR       INITDEFGAMMA(PC)              ; A0 = the handle of the device
        MOVEM.L   (SP)+,D1-D2/A0-A1
        MOVEQ     #0,D0
        RTS
