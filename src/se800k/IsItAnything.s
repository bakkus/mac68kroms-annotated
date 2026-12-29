; IsItAnything.s
; The test that accepts each drive
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; IsItAnything
;
; The test that accepts each drive. The first search uses it if there is no default startup disk.
; The next searches use it, but not if the default disk is a floppy disk.
;
; Out:   Z     set
; Uses:  none
; Apple: OS/StartMgr/StartSearch.a:1087-1089
;---------------------------------------------------------------------------------------------------
IsItAnything:
        CMP.W     D0,D0                         ; always equal
        RTS
