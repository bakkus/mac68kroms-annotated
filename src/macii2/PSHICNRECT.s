; PSHICNRECT.s
; Puts a rectangle of 32 x 32 pixels in the middle of the main screen on the stack
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PSHICNRECT
;
; Puts a rectangle of 32 x 32 pixels in the middle of the main screen on the stack. It returns with
; the rectangle on the stack, and the caller must remove it.
;
; In:    A5.L  the QuickDraw globals
; Out:   (SP)  the rectangle, 8 bytes
; Uses:  D0, D1, A0, A1
;---------------------------------------------------------------------------------------------------
PSHICNRECT:
        MOVE.L    #$200020,-(SP)                ; bottom 32, right 32
        CLR.L     -(SP)                         ; top 0, left 0
        MOVEA.L   (A5),A0
        PEA       screenBits+bounds(A0)         ; argument: the main screen
        PEA       4(SP)                         ; argument: the rectangle
        BSR.W     centerRect                    ; moves it to the middle of the screen
        ; The return address is above the rectangle. Move the rectangle up by 4 bytes, over the
        ; return address.
        MOVEA.L   8(SP),A0
        MOVE.L    4(SP),8(SP)
        MOVE.L    (SP)+,(SP)
        JMP       (A0)
