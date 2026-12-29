; ReactToFailure.s
; Selects what to do with a drive that has no good boot blocks
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; ReactToFailure
;
; Selects what to do with a drive that has no good boot blocks. A drive without a disk stays in the
; search. A floppy disk comes out, and the disk icon shows an X.
;
; In:    D0.W  the result of GetStartupInfo
;        A2.L  the drive
;        A6.L  as in BootMe
; Out:   D6    bit 10 set: show an X
; Uses:  D0, D1, D6, A0
; Apple: OS/StartMgr/StartSearch.a:921-939
;---------------------------------------------------------------------------------------------------
ReactToFailure:
        CMPI.W    #offLinErr,D0
        BEQ.S     ReactToFailure.exit           ; no disk, or a disk that is not ready: try it again in the next search
        CMPI.W    #noDriveErr,D0
        BEQ.S     ReactToFailure.notAgain
        BSR.W     EjectMe
        BEQ.S     ReactToFailure.showIt         ; no error from the eject. A different disk in this drive can be good
ReactToFailure.notAgain:
        BSR.W     NeverAgain
ReactToFailure.showIt:
        BSR.W     ShowDeviceFail
ReactToFailure.exit:
        RTS
