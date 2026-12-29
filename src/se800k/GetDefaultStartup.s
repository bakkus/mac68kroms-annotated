; GetDefaultStartup.s
; The trap _GetDefaultStartup: reads the default startup disk from the parameter RAM
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GetDefaultStartup
;
; The trap _GetDefaultStartup. It reads the default startup disk from the parameter RAM.
;
; In:    A0.L  memory for the 4 bytes: the drive number (-1 = all) and the driver (0 = no default)
; Out:   D0.W  the result of ReadXPRam
; Uses:  D0
; Apple: OS/StartMgr/StartSearch.a:1549-1556
;---------------------------------------------------------------------------------------------------
GetDefaultStartup:
        MOVE.L    #$00040078,D0                 ; 4 bytes at address $78
        _ReadXPRam
        RTS
