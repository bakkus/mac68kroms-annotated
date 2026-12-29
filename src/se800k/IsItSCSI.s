; IsItSCSI.s
; Examines if a drive is a SCSI disk
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; IsItSCSI
;
; Examines if a drive is a SCSI disk. The drivers for the SCSI IDs 0 to 7 have the numbers -33 to
; -40.
;
; In:    A2.L  the drive
; Out:   Z     set: a SCSI disk
; Uses:  D0
;---------------------------------------------------------------------------------------------------
IsItSCSI:
        MOVE.W    dQRefNum(A2),D0
        CMPI.W    #-$28,D0
        BCS.S     IsItSCSI.exit                 ; less than -40: Z is clear
        CMPI.W    #-$21,D0
        BHI.S     IsItSCSI.exit                 ; more than -33: Z is clear
        MOVEQ     #0,D0                         ; sets Z
IsItSCSI.exit:
        RTS
