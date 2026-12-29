; DISPOSCICON.s
; Frees a color icon: the block of the icon, its color table and its pixels
; $01F914-$01F92E
;
; The start of GETCCURSOR.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; DISPOSCICON                                                                               $01F914
;
; Frees a color icon: the block of the icon, its color table and its pixels. The routine does not
; look for NIL.
;
; In:    4(SP).L  the handle of the color icon
; Out:   none. The routine removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw/Patterns.a:2399-2416
;---------------------------------------------------------------------------------------------------
DISPOSCICON:
        MOVEA.L   (SP)+,A1                      ; the return address
        MOVEA.L   (SP),A0                       ; the argument stays on the stack for the end
        MOVEA.L   (A0),A0
        MOVE.L    iconPMap+pmTable(A0),-(SP)    ; keep it, because the icon is not locked
        MOVEA.L   iconData(A0),A0
        _DisposHandle
        MOVEA.L   (SP)+,A0                      ; the color table
        _DisposHandle
        MOVEA.L   (SP)+,A0                      ; the icon
        _DisposHandle
        JMP       (A1)
