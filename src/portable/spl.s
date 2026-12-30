; spl.s
; Sets the interrupt level
; $01B61E-$01B630
;
; The start of SMGRINITIALIZE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; spl                                                                                       $01B61E
;
; Sets the interrupt level. The other bits of the status register do not change.
;
; In:    4(SP).L  the level, 0 to 7 (from disable). The routine reads only its low word
; Out:   none
; Uses:  D0, D1
;---------------------------------------------------------------------------------------------------
spl:
        MOVE.W    SR,D0
        MOVE.W    6(SP),D1                      ; the caller removes the argument
        LSL.W     #8,D1                         ; bits 8 to 10 of SR have the level
        ANDI.W    #$F8FF,D0
        OR.W      D1,D0
        MOVE.W    D0,SR
        RTS
