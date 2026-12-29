; GrafDevice.s
; Sets the device number of the current port
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GrafDevice
;
; Sets the device number of the current port. The Font Manager gets this number, because the fonts
; for the screen and for a printer can be different.
;
; In:    4(SP).W  the device number
; Out:   none. The routine removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/GrafAsm.m.a:390-397
;---------------------------------------------------------------------------------------------------
GrafDevice:
        MOVEQ     #device,D0
        JMP       PortWord(PC)
