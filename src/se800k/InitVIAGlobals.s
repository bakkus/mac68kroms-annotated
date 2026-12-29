; InitVIAGlobals.s
; Puts the address of the VIA into low memory
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitVIAGlobals
;
; Puts the address of the VIA into low memory. The Mac II has 2 VIAs, and this is the address of
; VIA1. The other machines have one VIA. VIA2 has no variable.
;
; Out:   VIA   the address
; Uses:  none
;---------------------------------------------------------------------------------------------------
InitVIAGlobals:
        MOVE.L    #VBase,VIA
        RTS
