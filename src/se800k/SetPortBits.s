; SetPortBits.s
; Gives the current port a different bitmap. BackPat sets the background pattern
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SetPortBits
;
; Gives the current port a different bitmap. QuickDraw then draws in this bitmap and not on the
; screen.
;
; In:    4(SP).L  the address of the BitMap record
;        (A5).L   address of the QuickDraw globals
; Out:   none. The routine removes the argument
; Uses:  A0, A1
; Apple: QuickDraw/Classic/GrafAsm.m.a:401-417
;---------------------------------------------------------------------------------------------------
SetPortBits:
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        LEA       portBits(A0),A0
        MOVEA.L   4(SP),A1
        MOVE.L    (A1)+,(A0)+                   ; baseAddr
        MOVE.W    (A1)+,(A0)+                   ; rowBytes
SHARE_SetPortBits:
        MOVE.L    (A1)+,(A0)+                   ; bounds, or the pattern of BackPat
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (SP)+,(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; BackPat
;
; Sets the background pattern of the current port. The copy of the 8 bytes is in SetPortBits.
;
; In:    4(SP).L  the address of the pattern
;        (A5).L   address of the QuickDraw globals
; Out:   none. The routine removes the argument
; Uses:  A0, A1
; Apple: QuickDraw/Classic/GrafAsm.m.a:423-430
;---------------------------------------------------------------------------------------------------
BackPat:
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        LEA       bkPat(A0),A0
        MOVEA.L   4(SP),A1
        BRA.S     SHARE_SetPortBits
