; ShowDeviceFail.s
; Tells VisualUpdate to show the X, if the bad drive is a floppy drive
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; ShowDeviceFail
;
; Tells VisualUpdate to show the X, if the bad drive is a floppy drive.
;
; In:    A2.L  the drive
; Out:   D6    bit 10 set for a floppy drive
; Uses:  D6
;---------------------------------------------------------------------------------------------------
ShowDeviceFail:
        BSR.W     IsItFloppy
        BNE.S     ShowDeviceFail.exit
        BSR.W     EnableXFlash
ShowDeviceFail.exit:
        RTS
