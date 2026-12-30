; PenPat.s
; Sets the pattern of the pen. PenNormal sets the pen to its usual state
; $019DF8-$019E3A
;
; The start of StdLine.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PenPat                                                                                    $019DF8
;
; The trap _PenPat: sets a black and white pattern for the pen. In a color port the pen has a color
; pattern, and OLDPATTONEW puts the 8 bytes into one.
;
; PROCEDURE PenPat(pat: Pattern)
;
; In:    4(SP).L  the address of the 8 bytes of the pattern
;        (A5).L   address of the QuickDraw globals
; Out:   none. The routine removes the argument
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Lines.a:450-474
;---------------------------------------------------------------------------------------------------
PenPat:
        MOVEA.L   4(SP),A1
        MOVEA.L   (A5),A0                       ; the current port
        MOVEA.L   (A0),A0
SETPPAT:
        TST.W     portVersion(A0)               ; negative in a color port
        BMI.S     PenPat.NEWPPAT
        LEA       pnPat(A0),A0
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (A1)+,(A0)+
PenPat.DONE:
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS
PenPat.NEWPPAT:
        MOVE.L    A1,-(SP)                      ; the pattern
        PEA       pnPixPat(A0)                  ; the field with the handle
        JSR       ([$1A44.W,ZA0,ZA0.W])         ; trap $AB11: OLDPATTONEW
        BRA.S     PenPat.DONE

;---------------------------------------------------------------------------------------------------
; PenNormal                                                                                 $019E20
;
; The trap _PenNormal: sets the pen to its usual state: 1 by 1 pixel, mode patCopy, black. The
; location does not change.
;
; PROCEDURE PenNormal
;
; The pattern is the QuickDraw global black. If a program changes that global, the pen gets the
; changed pattern.
;
; In:    (A5).L  address of the QuickDraw globals
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Lines.a:477-489
;---------------------------------------------------------------------------------------------------
PenNormal:
        MOVEA.L   (A5),A0
        LEA       black(A0),A1                  ; A1 = the pattern
        MOVEA.L   (A0),A0                       ; the current port
        MOVE.L    #$10001,pnSize(A0)            ; 1 by 1
        MOVE.W    #patCopy,pnMode(A0)
        MOVE.L    (SP),-(SP)                    ; the return address one more time, because PenPat removes an argument
        BRA.S     SETPPAT                       ; the end of PenPat sets the pattern
