; InBootMask.s
; Examines if BootMask has a bit for a drive
;
; The start of FindStartupDevice.s also tells about this file.
;
; FAULTS. InBootMask has a fault.

;---------------------------------------------------------------------------------------------------
; InBootMask
;
; Examines if BootMask has a bit for a drive. It has bits for the drives 0 to 15 of the floppy, HD20
; and SCSI drivers. IsReject accepts each other drive. Thus the search can select a disk in a drive
; with a higher number again and again, also if no boot from it is possible. In the Mac II, this is
; also true for a disk on a card.
;
; In:    A2.L  the drive
; Out:   Z     set: there is a bit
; Uses:  D0
;---------------------------------------------------------------------------------------------------
InBootMask:
        BSR.W     IsItFloppy
        BEQ.S     InBootMask.known
        BSR.W     IsItHD20
        BEQ.S     InBootMask.known
        BSR.W     IsItSCSI
        BNE.S     InBootMask.exit
InBootMask.known:
        CMPI.W    #15,dQDrive(A2)
        BHI.S     InBootMask.exit               ; the number is too high: Z is clear
        MOVEQ     #0,D0                         ; sets Z
InBootMask.exit:
        RTS
