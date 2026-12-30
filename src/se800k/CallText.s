; CallText.s
; Draws text with the text routine of the current port
;
; The start of StdText.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; CallText
;
; Draws text with the text routine of the current port. If the port has no grafProcs, it uses
; StdText. The scale is 1:1. The routine puts the 2 scale arguments below the arguments of the
; caller, and jumps. Thus the text routine returns to the caller of CallText and removes all 4
; arguments.
;
; In:    4(SP).L  the address of the characters
;        8(SP).W  the number of characters
;        (A5).L  address of the QuickDraw globals
; Out:   none. The text routine removes the arguments
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Text.a:227-244
;---------------------------------------------------------------------------------------------------
CallText:
        MOVEA.L   (SP)+,A0
        MOVE.L    #$10001,-(SP)                 ; numer = 1,1
        MOVE.L    (SP),-(SP)                    ; denom = 1,1
        MOVE.L    A0,-(SP)                      ; the return address
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        MOVE.L    grafProcs(A0),D0
        MOVEA.L   JStdText,A0                   ; the trap table has the address, thus a patch of the trap is also in use here
        BEQ.S     CallText.USESTD               ; no grafProcs. MOVEA does not change the condition codes, this is the result for D0
        MOVEA.L   D0,A0
        MOVEA.L   textProc(A0),A0
CallText.USESTD:
        JMP       (A0)
