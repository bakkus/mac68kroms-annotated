; MOVE.s
; Moves the pen by a distance
; $019CB4-$019CC8
;
; The start of StdLine.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; MOVE                                                                                      $019CB4
;
; Moves the pen by a distance. It does not draw.
;
; PROCEDURE Move(dh, dv: INTEGER)
;
; In:    6(SP).W  horizontal distance
;        4(SP).W  vertical distance
;        (A5).L  address of the QuickDraw globals
; Out:   none
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Lines.a:229-246
; Map:   MOVE and MOOV
;---------------------------------------------------------------------------------------------------
MOVE:
MOOV:
        MOVEA.L   (SP)+,A0
        MOVE.W    (SP)+,D0                      ; vertical
        MOVE.W    (SP)+,D1                      ; horizontal
        MOVEA.L   (A5),A1
        MOVEA.L   (A1),A1
        ADD.W     D0,pnLoc+v(A1)
        ADD.W     D1,pnLoc+h(A1)
        BRA.S     COMMONMOVEEND
