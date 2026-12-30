; getSysVersion.s
; Selector 'sysv': the version of the System file, from SysVersion
; $01686E-$016882
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; getSysVersion                                                                             $01686E
;
; Selector 'sysv': the version of the System file, from SysVersion. It is 0 before the System file
; is open.
;
; Name:  Apple, GestaltFunction.a:456
; In:    4(SP).L  address of the answer
;        8(SP).L  the selector
; Out:   $C(SP).W  0
; Uses:  A0
; Apple: OS/Gestalt/GestaltFunction.a:456-458
;---------------------------------------------------------------------------------------------------
getSysVersion:
        MOVEA.L   4(SP),A0
        MOVE.W    SysVersion,2(A0)              ; the high word is 0 from getGestalt
        CLR.W     $C(SP)                        ; no error
        MOVEA.L   (SP)+,A0
        ADDQ.L    #8,SP                         ; the 2 arguments
        JMP       (A0)
