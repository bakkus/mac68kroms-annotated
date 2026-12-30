; getRomVersion.s
; Selector 'romv': the version of the ROM, the word at 8 in the ROM
; $016882-$01689A
;
; The start of _FC2X.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; getRomVersion                                                                             $016882
;
; Selector 'romv': the version of the ROM, the word at 8 in the ROM. It is $037A here.
;
; Name:  Apple, GestaltFunction.a:465
; In:    4(SP).L  address of the answer
;        8(SP).L  the selector
; Out:   $C(SP).W  0
; Uses:  A0, A1
; Apple: OS/Gestalt/GestaltFunction.a:465-468
;---------------------------------------------------------------------------------------------------
getRomVersion:
        MOVEA.L   4(SP),A0
        MOVEA.L   ROMBase,A1
        MOVE.W    8(A1),2(A0)                   ; the high word is 0 from getGestalt
        CLR.W     $C(SP)                        ; no error
        MOVEA.L   (SP)+,A0
        ADDQ.L    #8,SP
        JMP       (A0)
