; DISPOSPIXMAP.s
; Frees a pixel map and its color table
; $01EB2E-$01EB48
;
; The start of OPENCPORT.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; DISPOSPIXMAP                                                                              $01EB2E
;
; Frees a pixel map and its color table. The memory with the pixels is not part of it. The routine
; does not look for NIL.
;
; In:    4(SP).L  the handle of the PixMap
; Out:   none. The routine removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw/ColorAsm.a:529-548
;---------------------------------------------------------------------------------------------------
DISPOSPIXMAP:
        MOVEA.L   4(SP),A1
        MOVEA.L   (A1),A1
        MOVE.L    pmTable(A1),-(SP)
        JSR       ([$1690.W,ZA0,ZA0.W])         ; _DisposCTable
        MOVEA.L   4(SP),A0
        _DisposHandle
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS
