; SetDefaultStartup.s
; The trap _SetDefaultStartup: writes the default startup disk to the parameter RAM
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SetDefaultStartup
;
; The trap _SetDefaultStartup. It writes the default startup disk to the parameter RAM.
;
; In:    A0.L  the 4 bytes, as in GetDefaultStartup
; Out:   D0.W  the result of WriteXPRam
; Uses:  D0
; Apple: OS/StartMgr/StartSearch.a:1579-1586
;---------------------------------------------------------------------------------------------------
SetDefaultStartup:
        MOVE.L    #$00040078,D0                 ; 4 bytes at address $78
        _WriteXPRam
        RTS
