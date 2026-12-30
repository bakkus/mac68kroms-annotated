; InBootMask.s
; Tests if a drive has a bit in the boot mask
; $002AC8-$002ADA
;
; The start of FindStartupDevice.s also tells about this file.
;
; FAULTS. InBootMask has a fault.

;---------------------------------------------------------------------------------------------------
; InBootMask                                                                                $002AC8
;
; Tests if a drive has a bit in the boot mask. The mask has bits only for the drive numbers 0 to 15.
;
; In:    A2.L  the drive queue entry
; Out:   Z     1 = the number is 0 to 15, 0 = it is negative or too high
; Uses:  D0
;---------------------------------------------------------------------------------------------------
InBootMask:
        TST.W     dQDrive(A2)
        BMI.S     InBootMask.exit               ; a negative number: Z is 0
        CMPI.W    #15,dQDrive(A2)
        BHI.S     InBootMask.exit               ; the number is too high: Z is 0
        MOVEQ     #0,D0                         ; sets Z
InBootMask.exit:
        RTS
