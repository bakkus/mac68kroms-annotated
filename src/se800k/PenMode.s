; PenMode.s
; Sets the transfer mode of the pen
;
; The start of StdLine.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PenMode
;
; Sets the transfer mode of the pen. In the SE and the Portable, DrawLine draws only with the
; pattern modes 8 to 15. In the Mac II, DrawLine sets bit 3 of the mode for a slanted line and for
; FASTLINE. Thus the modes 0 to 7 then have the effect of 8 to 15. It also accepts the arithmetic
; modes ($20 to $2F) and the highlight ($32 or $3A).
;
; PROCEDURE PenMode(mode: INTEGER)
;
; In:    4(SP).W  the mode
; Out:   none
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Lines.m.a:357-365
;---------------------------------------------------------------------------------------------------
PenMode:
        MOVEQ     #pnMode,D0
        JMP       PortWord(PC)                  ; PortWord puts the argument at this offset in the port
