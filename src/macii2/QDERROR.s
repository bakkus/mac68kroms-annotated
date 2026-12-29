; QDERROR.s
; Gives the last error of Color QuickDraw or the Color Manager, and clears it
; $025D82-$025D8E
;
; The start of UPDATEPIXMAP.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; QDERROR                                                                                   $025D82
;
; Gives the last error of Color QuickDraw or the Color Manager, and clears it.
;
; FUNCTION QDError: INTEGER
;
; In:    none
; Out:   4(SP).W  the error, 0 = none
;        QDErr    0
; Uses:  no registers
; Apple: QuickDraw/ColorMgr.a:2442-2446
;---------------------------------------------------------------------------------------------------
QDERROR:
        MOVE.W    QDErr,4(SP)                   ; the result
        CLR.W     QDErr
        RTS
