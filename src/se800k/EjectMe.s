; EjectMe.s
; Ejects the disk of the drive in the parameter block
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; EjectMe
;
; Ejects the disk of the drive in the parameter block.
;
; In:    A6.L  as in BootMe, with the drive in the parameter block
; Out:   A0.L  the parameter block
;        Z     set: Control gave no error. The disk can still be in the drive: an empty drive also
;        gives 0, and in the SE family and the Portable an HD20 and a drive of .EDisk
;        D0.W  the result of Control
; Uses:  D0, A0
; Apple: OS/StartMgr/StartSearch.a:871-874
;---------------------------------------------------------------------------------------------------
EjectMe:
        LEA       MyIOPBA6(A6),A0
        MOVE.W    #ejectCode,csCode(A0)
        _Control
        RTS
