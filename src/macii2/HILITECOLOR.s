; HILITECOLOR.s
; Sets the highlight color of the current port
; $01ED08-$01ED0C
;
; The start of OPENCPORT.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; HILITECOLOR                                                                               $01ED08
;
; Sets the highlight color of the current port. For an old port it does nothing. The code continues
; in OPCOLOR.
;
; In:    4(SP).L  the address of the color, an RGBColor
; Out:   none. The routine removes the argument
; Uses:  D0, D2, A0, A1
; Apple: QuickDraw/ColorAsm.a:863-875
;---------------------------------------------------------------------------------------------------
HILITECOLOR:
        MOVEQ     #rgbHiliteColor,D0
        BRA.S     SETGRAFVARSCOMMON
