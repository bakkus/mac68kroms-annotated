; PutPicPat.s
; Adds a pattern to the open picture
;
; The start of StdComment.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PutPicPat
;
; Adds a pattern to the open picture. It puts the count 8 below the return address. Then the stack
; is correct for PutPicData, which returns to the caller.
;
; PROCEDURE PutPicPat(pat: Pattern)
;
; In:    4(SP).L  address of the pattern
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:2572-2581
;---------------------------------------------------------------------------------------------------
PutPicPat:
        MOVEA.L   (SP)+,A0
        MOVE.W    #8,-(SP)                      ; byteCount
        MOVE.L    A0,-(SP)
        JMP       PutPicData(PC)
