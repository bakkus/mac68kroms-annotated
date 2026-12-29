; IsItHD20.s
; Examines if a drive is an HD20 hard disk
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; IsItHD20
;
; Examines if a drive is an HD20 hard disk. The Mac II has no driver for this disk.
;
; In:    A2.L  the drive
; Out:   Z     set: an HD20
; Uses:  none
;---------------------------------------------------------------------------------------------------
IsItHD20:
        CMPI.W    #-2,dQRefNum(A2)              ; the driver of the HD20
        RTS
