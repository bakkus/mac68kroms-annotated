; HidePen.s
; Hides the pen. ShowPen shows it again
;
; The start of StdLine.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; HidePen
;
; Hides the pen: lowers the level pnVis of the port by 1. While pnVis is negative, the standard
; routines do not draw in the port. CopyMask does not examine pnVis.
;
; PROCEDURE HidePen
;
; In:    (A5).L  address of the QuickDraw globals
; Out:   none
; Uses:  D0, A0
; Apple: QuickDraw/Classic/Lines.m.a:274-281
;
;---------------------------------------------------------------------------------------------------
HidePen:
        MOVEQ     #-1,D0
        BRA.S     SHARE_HidePen

;---------------------------------------------------------------------------------------------------
; ShowPen
;
; Shows the pen again: increases the level pnVis of the port by 1. Each ShowPen balances one
; HidePen. The level can become more than 0.
;
; PROCEDURE ShowPen
;
; In:    (A5).L  address of the QuickDraw globals
; Out:   none
; Uses:  D0, A0
; Apple: QuickDraw/Classic/Lines.m.a:289-293
;---------------------------------------------------------------------------------------------------
ShowPen:
        MOVEQ     #1,D0
SHARE_HidePen:
        MOVEA.L   (A5),A0                       ; HidePen continues here, with -1 in D0
        MOVEA.L   (A0),A0
        ADD.W     D0,pnVis(A0)
        RTS
