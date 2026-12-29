; SETOSDEFAULT.s
; The trap _SetOSDefault: writes the type of the operating system to the parameter RAM
; $001578-$001582
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SETOSDEFAULT                                                                              $001578
;
; The trap _SetOSDefault. It writes the type of the operating system to the parameter RAM.
;
; In:    A0.L  the 2 bytes, as in GETOSDEFAULT
; Out:   D0.W  the result of WriteXPRam
; Uses:  D0
;---------------------------------------------------------------------------------------------------
SETOSDEFAULT:
        MOVE.L    #$20076,D0                    ; 2 bytes at address $76
        _WriteXPRam
        RTS
