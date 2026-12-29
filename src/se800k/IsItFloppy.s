; IsItFloppy.s
; Examines if a drive is a floppy drive
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; IsItFloppy
;
; Examines if a drive is a floppy drive.
;
; In:    A2.L  the drive
; Out:   Z     set: a floppy drive
; Uses:  none
; Apple: OS/StartMgr/StartSearch.a:1069-1070
;---------------------------------------------------------------------------------------------------
IsItFloppy:
        CMPI.W    #-5,dQRefNum(A2)              ; the .Sony driver
        RTS
