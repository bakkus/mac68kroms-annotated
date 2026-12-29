; GETOSDEFAULT.s
; The trap _GetOSDefault: reads the type of the operating system from the parameter RAM
; $00156E-$001578
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GETOSDEFAULT                                                                              $00156E
;
; The trap _GetOSDefault. It reads the type of the operating system for the start from the parameter
; RAM.
;
; In:    A0.L  memory for 2 bytes: a reserved byte and the type
; Out:   D0.W  the result of ReadXPRam
; Uses:  D0
;---------------------------------------------------------------------------------------------------
GETOSDEFAULT:
        MOVE.L    #$20076,D0                    ; 2 bytes at address $76
        _ReadXPRam
        RTS
