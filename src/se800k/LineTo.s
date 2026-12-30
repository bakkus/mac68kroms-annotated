; LineTo.s
; Draws a line from the pen to a point and moves the pen there
;
; The start of StdLine.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; LineTo
;
; Draws a line from the pen to a point and moves the pen there. The work is in the line routine of
; the port, or in StdLine if grafProcs of the port is nil.
;
; PROCEDURE LineTo(h, v: INTEGER)
;
; In:    6(SP).W  horizontal coordinate
;        4(SP).W  vertical coordinate
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Lines.m.a:143-158
;---------------------------------------------------------------------------------------------------
LineTo:
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        MOVE.L    grafProcs(A0),D0              ; sets Z if it is nil
        ; JStdLine is the entry of _StdLine in the trap table. Thus a patch of that trap also works
        ; here. MOVEA does not change Z.
        MOVEA.L   JStdLine,A0
        BEQ.S     LineTo.USESTD                 ; use the standard routine
        MOVEA.L   D0,A0
        MOVEA.L   lineProc(A0),A0
LineTo.USESTD:
        JMP       (A0)                          ; the argument stays on the stack: the routine goes back to the caller of LineTo
