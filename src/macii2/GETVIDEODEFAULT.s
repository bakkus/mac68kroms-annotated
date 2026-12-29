; GETVIDEODEFAULT.s
; The trap _GetVideoDefault: reads the main screen from the parameter RAM
; $001582-$00158C
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GETVIDEODEFAULT                                                                           $001582
;
; The trap _GetVideoDefault. It reads from the parameter RAM which video card has the main screen.
;
; In:    A0.L  memory for 2 bytes: the slot and the ID of the sResource
; Out:   D0.W  the result of ReadXPRam
; Uses:  D0
;---------------------------------------------------------------------------------------------------
GETVIDEODEFAULT:
        MOVE.L    #$20080,D0                    ; 2 bytes at address $80
        _ReadXPRam
        RTS
