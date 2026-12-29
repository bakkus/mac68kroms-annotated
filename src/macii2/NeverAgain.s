; NeverAgain.s
; Removes a drive from the search: it clears the bit of the drive in BootMask
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; NeverAgain
;
; Removes a drive from the search: it clears the bit of the drive in BootMask.
;
; In:    A2.L  the drive
; Out:   none
; Uses:  D0, D1
; Apple: OS/StartMgr/StartSearch.a:929-934 (@This1NoMo)
;---------------------------------------------------------------------------------------------------
NeverAgain:
        BSR.W     InBootMask
        BNE.S     NeverAgain.exit               ; BootMask has no bit for this drive
        MOVE.W    dQDrive(A2),D1
        MOVE.W    BootMask,D0
        BCLR      D1,D0                         ; no permission for this drive
        MOVE.W    D0,BootMask
NeverAgain.exit:
        RTS
