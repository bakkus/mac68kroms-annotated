; SETFILLPAT.s
; Puts a pattern into the current port as the fill pattern
; $01EF16-$01EF4A
;
; The start of GETCCURSOR.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SETFILLPAT                                                                                $01EF16
;
; Puts a pattern into the current port as the fill pattern. FillRect, FillOval and the other fill
; calls use it, and also the calls for color patterns, such as FillCRect.
;
; In:    4(SP).L  D0 = 0: the address of a pattern of 8 bytes. D0 not 0: the handle of a PixPat
;        D0.W  the kind of the pattern
;        (A5).L  address of the QuickDraw globals
; Out:   none. The routine removes the argument
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Patterns.a:366-403
;---------------------------------------------------------------------------------------------------
SETFILLPAT:
        MOVEA.L   4(SP),A1
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        TST.W     D0
        BEQ.S     SETFILLPAT.oldPattern
        MOVE.L    A1,-(SP)
        JSR       PHILPIXPAT(PC)
        BRA.S     SETFILLPAT.done
SETFILLPAT.oldPattern:
        TST.W     portVersion(A0)               ; bit 15 = a color port
        BPL.S     SETFILLPAT.oldPort
        MOVE.L    A1,-(SP)
        PEA       fillPixPat(A0)
        JSR       ([$1A44.W,ZA0,ZA0.W])         ; trap $AB11: OLDPATTONEW
        BRA.S     SETFILLPAT.done
SETFILLPAT.oldPort:
        LEA       fillPat(A0),A0
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (A1)+,(A0)+
SETFILLPAT.done:
        RTD       #4
