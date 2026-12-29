; GetStartupInfo.s
; Reads the boot blocks of a disk, and examines their signature
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GetStartupInfo
;
; Reads the first 1024 bytes of the disk to the memory at A6, and examines their signature, 'LK'.
;
; In:    A0.L  the parameter block with the drive
;        A6.L  memory for the boot blocks
; Out:   Z     set: good boot blocks
;        D0.W  the result of Read
; Uses:  D0
; Apple: OS/StartMgr/StartSearch.a:891-902
;---------------------------------------------------------------------------------------------------
GetStartupInfo:
        MOVE.W    #fsFromStart,ioPosMode(A0)
        CLR.L     ioPosOffset(A0)
        MOVE.L    A6,ioBuffer(A0)
        MOVE.L    #1024,ioReqCount(A0)
        _Read
        BNE.S     GetStartupInfo.exit           ; read error
        CMPI.W    #'LK',(A6)
GetStartupInfo.exit:
        RTS
