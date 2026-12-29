; PenNormal.s
; Sets the pen to its usual state
;
; The start of StdLine.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PenNormal
;
; Sets the pen to its usual state: 1 by 1 pixel, mode patCopy, black. The location does not change.
;
; PROCEDURE PenNormal
;
; In:    (A5).L  address of the QuickDraw globals
; Out:   none
; Uses:  D0, A0
; Apple: QuickDraw/Classic/Lines.m.a:386-399
;---------------------------------------------------------------------------------------------------
PenNormal:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.L    #$10001,pnSize(A0)            ; 1 by 1
        MOVE.W    #patCopy,pnMode(A0)
        MOVEQ     #-1,D0                        ; all bits 1: black
        MOVE.L    D0,pnPat(A0)
        MOVE.L    D0,pnPat+4(A0)
        RTS
