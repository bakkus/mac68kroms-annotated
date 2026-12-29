; NeverAgain.s
; Must remove a drive from the search, but has an error and no effect
; $000EE2-$000EF4
;
; The start of FindStartupDevice.s also tells about this file.
;
; FAULTS. NeverAgain has a fault.

;---------------------------------------------------------------------------------------------------
; NeverAgain                                                                                $000EE2
;
; This routine has an error and no effect. It must remove a drive from the search, but it clears the
; bit only in D0 and does not write BootMask back. Thus the search reads a bad hard disk again and
; again. The 1994 source has the missing instruction (StartSearch.a:934).
;
; In:    A2.L  the drive
; Out:   none
; Uses:  D0, D1
;---------------------------------------------------------------------------------------------------
NeverAgain:
        BSR.W     InBootMask
        BNE.S     NeverAgain.exit               ; BootMask has no bit for this drive
        MOVE.W    dQDrive(A2),D1
        MOVE.W    BootMask,D0
        BCLR      D1,D0                         ; a MOVE.W D0,BootMask is missing after this
NeverAgain.exit:
        RTS
