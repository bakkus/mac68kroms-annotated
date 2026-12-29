; OPCOLOR.s
; Sets the operand of the arithmetic transfer modes for the current port
; $01ED0C-$01ED2C
;
; The start of OPENCPORT.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; OPCOLOR                                                                                   $01ED0C
;
; Sets the operand of the arithmetic transfer modes for the current port: the weights of blend, and
; the limit of addPin and subPin. The 2 colors are not in the port record, but in the record behind
; grafVars. For an old port the routine does nothing.
;
; In:    4(SP).L  the address of the color, an RGBColor
; Out:   none. The routine removes the argument
; Uses:  D0, D2, A0, A1
; Apple: QuickDraw/ColorAsm.a:879-902
;---------------------------------------------------------------------------------------------------
OPCOLOR:
        MOVEQ     #rgbOpColor,D0
SETGRAFVARSCOMMON:
        MOVE.L    (SP)+,D2                      ; D2 = the return address
        MOVEA.L   (SP)+,A1                      ; A1 = the color
        MOVEA.L   ([A5,ZA0.W]),A0               ; A0 = the current port
        TST.W     portVersion(A0)               ; bit 15 = a color port
        BPL.S     OPCOLOR.done                  ; an old port
        MOVEA.L   ([grafVars.W,A0,ZA0.W]),A0
        ADDA.W    D0,A0                         ; the field for the color
        MOVE.L    (A1)+,(A0)+                   ; red and green
        MOVE.W    (A1),(A0)                     ; blue
OPCOLOR.done:
        MOVEA.L   D2,A0
        JMP       (A0)
