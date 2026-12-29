; IsReject.s
; Looks in BootMask for a drive that is not permitted
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; IsReject
;
; Looks in BootMask for a drive that is not permitted. In the SE, BootMe clears the bit of a drive
; when a boot from it is not possible and the eject gives an error. For an HD20, an error is not
; necessary. In the Mac II and the Portable, NeverAgain clears it if the driver does not know the
; drive. NeverAgain also clears it if the eject of a disk without good boot blocks gives an error.
; BootMe of the Mac II clears it when a boot is not possible and the eject gives an error. BootMe of
; the Portable clears it when a boot is not possible and the disk stays in the drive.
;
; In:    A2.L  the drive
; Out:   Z     set: do not use the drive
; Uses:  D0, D1
;---------------------------------------------------------------------------------------------------
IsReject:
        BSR.W     InBootMask
        BNE.S     IsReject.exit                 ; BootMask has no bit for this drive: accept it
        MOVE.W    dQDrive(A2),D1
        MOVE.W    BootMask,D0
        BTST      D1,D0
IsReject.exit:
        RTS
