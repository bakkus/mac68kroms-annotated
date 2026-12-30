; disable.s
; Turns off all interrupts and gives the level that they had
; $01B60E-$01B61E
;
; The start of SMGRINITIALIZE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; disable                                                                                   $01B60E
;
; Turns off all interrupts and gives the level that they had. The Notification Manager puts the
; level back with spl.
;
; Out:   D0.W  the interrupt level before the call, 0 to 7
;        SR    the level is 7
; Uses:  D0
;---------------------------------------------------------------------------------------------------
disable:
        MOVEQ     #0,D0
        MOVE.W    SR,D0
        LSR.W     #8,D0
        ANDI.W    #7,D0
        ; This also stops level 4, the switch of the programmer.
        ORI.W     #$700,SR
        RTS
