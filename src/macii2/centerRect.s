; centerRect.s
; Moves a rectangle to the middle of another one
;
; The start of GNEFilter.s also tells about this file, in the Portable that of FindStartupDevice.s.

;---------------------------------------------------------------------------------------------------
; centerRect
;
; Moves a rectangle to the middle of another one. Its size does not change.
;
; In:    4(SP).L  the rectangle to move
;        8(SP).L  the other rectangle, for example the screen
; Out:   the rectangle at 4(SP) has its new place. The routine removes the arguments
; Uses:  D0, D1, A0, A1
;---------------------------------------------------------------------------------------------------
centerRect:
        MOVEA.L   8(SP),A0
        MOVEA.L   4(SP),A1
        BSR.S     CenterRectSide                ; top and bottom
        ADDQ.L    #2,A0                         ; the same for left and right
        ADDQ.L    #2,A1
        BSR.S     CenterRectSide
        MOVEA.L   (SP)+,A0                      ; the return address
        ADDQ.W    #8,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; CenterRectSide
;
; Moves one direction of a rectangle to the middle: top and bottom, or left and right. The two
; coordinates are 4 bytes apart in a rectangle.
;
; In:    A0.L  the first coordinate of the outer rectangle
;        A1.L  the first coordinate of the rectangle to move
; Out:   none
; Uses:  D0, D1
; Name:  ours, @TranslateEdge in StartSearch.a:1262 (the same calculation inside a different routine)
;---------------------------------------------------------------------------------------------------
CenterRectSide:
        MOVE.W    bottom-top(A0),D0
        SUB.W     (A0),D0                       ; the size of the outer rectangle
        MOVE.W    bottom-top(A1),D1
        SUB.W     (A1),D1                       ; D1 = the size of the rectangle to move
        SUB.W     D1,D0
        ASR.W     #1,D0                         ; half the space that is left
        ADD.W     (A0),D0
        MOVE.W    D0,(A1)                       ; the new top, or left
        ADD.W     D1,D0
        MOVE.W    D0,bottom-top(A1)             ; the new bottom, or right
        RTS
