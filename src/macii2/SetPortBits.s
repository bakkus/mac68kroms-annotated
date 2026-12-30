; SetPortBits.s
; Gives the current port a different bitmap. BackPat sets the background pattern
; $01E764-$01E7A6
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SetPortBits                                                                               $01E764
;
; Gives the current port a different bitmap. QuickDraw then draws in this bitmap and not on the
; screen. For a color port the routine does nothing, because the field has the handle of a pixel map
; there. SETCPORTPIX is the call for a color port.
;
; In:    4(SP).L  the address of the BitMap record
;        (A5).L   address of the QuickDraw globals
; Out:   none. The routine removes the argument
; Uses:  A0, A1
; Apple: QuickDraw/GrafAsm.a:720-739
;---------------------------------------------------------------------------------------------------
SetPortBits:
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        LEA       portBits(A0),A0
        TST.W     rowBytes(A0)                  ; bit 15 = a color port
        BMI.S     DONESHARE                     ; a color port: change nothing
        MOVEA.L   4(SP),A1
        MOVE.L    (A1)+,(A0)+                   ; baseAddr
        MOVE.W    (A1)+,(A0)+                   ; rowBytes
SHARE_SetPortBits:
        MOVE.L    (A1)+,(A0)+                   ; bounds, or the pattern of BackPat
        MOVE.L    (A1)+,(A0)+
DONESHARE:
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS

;---------------------------------------------------------------------------------------------------
; BackPat                                                                                   $01E782
;
; Sets the background pattern of the current port. The copy of the 8 bytes is in SetPortBits. A
; color port has the handle of a PixPat in place of the 8 bytes. For it, OLDPATTONEW makes a PixPat
; from the old pattern.
;
; In:    4(SP).L  the address of the pattern, 8 bytes
;        (A5).L   address of the QuickDraw globals
; Out:   none. The routine removes the argument
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/GrafAsm.a:747-758
;---------------------------------------------------------------------------------------------------
BackPat:
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        TST.W     portBits+rowBytes(A0)         ; bit 15 = a color port
        BMI.S     BackPat.NEWBACKPAT
        LEA       bkPat(A0),A0
        MOVEA.L   4(SP),A1
        BRA.S     SHARE_SetPortBits
BackPat.NEWBACKPAT:
        MOVE.L    4(SP),-(SP)
        PEA       bkPixPat(A0)                  ; the address of the field, because the handle can change
        JSR       ([$1A44.W,ZA0,ZA0.W])         ; trap $AB11: OLDPATTONEW
        BRA.S     DONESHARE
