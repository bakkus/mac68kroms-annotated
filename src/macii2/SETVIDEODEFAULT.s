; SETVIDEODEFAULT.s
; The trap _SetVideoDefault: writes the main screen to the parameter RAM
; $00158C-$001596
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SETVIDEODEFAULT                                                                           $00158C
;
; The trap _SetVideoDefault. It writes the video card of the main screen to the parameter RAM.
;
; In:    A0.L  the 2 bytes, as in GETVIDEODEFAULT
; Out:   D0.W  the result of WriteXPRam
; Uses:  D0
;---------------------------------------------------------------------------------------------------
SETVIDEODEFAULT:
        MOVE.L    #$20080,D0                    ; 2 bytes at address $80
        _WriteXPRam
        RTS
