; SetClip.s
; Copies a region into the clip region of the current port. GetClip does the opposite
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SetClip
;
; Copies a region into the clip region of the current port. It puts clipRgn below the argument on
; the stack and jumps to CopyRgn, which returns to the caller.
;
; In:    4(SP).L  the region, a handle
;        (A5).L   address of the QuickDraw globals
; Out:   none. CopyRgn removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/GrafAsm.m.a:521-534
;---------------------------------------------------------------------------------------------------
SetClip:
        MOVEA.L   (SP)+,A0
        MOVEA.L   GrafGlobals(A5),A1
        MOVEA.L   thePort(A1),A1
        MOVE.L    clipRgn(A1),-(SP)             ; the destination
        BRA.S     SHARE_SetClip

;---------------------------------------------------------------------------------------------------
; GetClip
;
; Copies the clip region of the current port into a region of the caller. It puts the 2 regions on
; the stack and jumps to CopyRgn, which returns to the caller.
;
; In:    4(SP).L  the region for the copy, a handle
;        (A5).L   address of the QuickDraw globals
; Out:   the region. CopyRgn removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/GrafAsm.m.a:540-552
;---------------------------------------------------------------------------------------------------
GetClip:
        MOVEA.L   (SP)+,A0
        MOVE.L    (SP)+,D0
        MOVEA.L   GrafGlobals(A5),A1
        MOVEA.L   thePort(A1),A1
        MOVE.L    clipRgn(A1),-(SP)             ; the source
        MOVE.L    D0,-(SP)                      ; the destination
SHARE_SetClip:
        MOVE.L    A0,-(SP)
        JMP       CopyRgn(PC)
