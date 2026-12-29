; NEWPORT.s
; Gives a new port its 2 regions, visRgn and clipRgn
; $01E5BC-$01E5DC
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; NEWPORT                                                                                   $01E5BC
;
; Gives a new port its 2 regions, visRgn and clipRgn. Both are empty regions.
;
; In:    4(SP).L  the port
; Out:   visRgn and clipRgn of the port. The routine removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw/GrafAsm.a:424-440
;---------------------------------------------------------------------------------------------------
NEWPORT:
        CLR.L     -(SP)
        JSR       ([$1160.W,ZA0,ZA0.W])         ; _NewRgn
        CLR.L     -(SP)
        JSR       ([$1160.W,ZA0,ZA0.W])         ; _NewRgn
        MOVEA.L   $C(SP),A0                     ; the port, above the 2 regions and the return address
        MOVE.L    (SP)+,clipRgn(A0)
        MOVE.L    (SP)+,visRgn(A0)
        MOVE.L    (SP)+,(SP)                    ; the return address moves up 4 bytes
        RTS
