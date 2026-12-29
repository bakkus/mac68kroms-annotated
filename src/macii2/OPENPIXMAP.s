; OPENPIXMAP.s
; Makes the blocks for a pixel map and its color table
; $01EAFE-$01EB1E
;
; The start of OPENCPORT.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; OPENPIXMAP                                                                                $01EAFE
;
; Makes the blocks for a pixel map and its color table. The color table goes into pmTable, and all
; other fields are 0.
;
; In:    none
; Out:   4(SP).L  the handle of the PixMap. The caller makes the space for it before the call
; Uses:  D0, A0, A1
; Apple: QuickDraw/ColorAsm.a:493-511
;---------------------------------------------------------------------------------------------------
OPENPIXMAP:
        CLR.L     -(SP)
        MOVE.W    #pmRec,-(SP)
        JSR       NewHandle(PC)
        CLR.L     -(SP)
        JSR       NEWCTAB(PC)
        MOVE.L    (SP)+,D0                      ; the color table
        MOVEA.L   (SP)+,A0                      ; the pixel map
        MOVE.L    A0,4(SP)
        MOVEA.L   (A0),A0
        MOVE.L    D0,pmTable(A0)
        RTS
