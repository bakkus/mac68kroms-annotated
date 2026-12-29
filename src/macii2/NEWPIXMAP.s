; NEWPIXMAP.s
; Makes a new pixel map with the fields of the current device
; $01EB1E-$01EB2E
;
; The start of OPENCPORT.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; NEWPIXMAP                                                                                 $01EB1E
;
; Makes a new pixel map with the fields of the current device. It has its own color table, which is
; all 0.
;
; In:    none
; Out:   4(SP).L  the handle of the PixMap. The caller makes the space for it before the call
; Uses:  D0, A0, A1
; Apple: QuickDraw/ColorAsm.a:514-526
;---------------------------------------------------------------------------------------------------
NEWPIXMAP:
        CLR.L     -(SP)
        JSR       OPENPIXMAP(PC)
        MOVE.L    (SP),8(SP)                    ; the result. The handle also stays as the argument for INITPIXMAP
        JSR       INITPIXMAP(PC)
        RTS
