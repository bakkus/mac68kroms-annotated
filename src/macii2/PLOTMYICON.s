; PLOTMYICON.s
; Draws an icon in the middle of the main screen
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PLOTMYICON
;
; Draws an icon in the middle of the main screen.
;
; In:    A0.L  the icon: 32 rows of 4 bytes, and then the same for its mask
;        A5.L  the QuickDraw globals, with an open port
; Out:   none
; Uses:  D0-D2, A0, A1 in the Mac II. D0, D1, A0, A1 in the Portable
;---------------------------------------------------------------------------------------------------
PLOTMYICON:
        MOVE.L    A0,-(SP)
        BSR.W     PSHICNRECT                    ; the rectangle for the icon is on the stack now
        MOVE.L    SP,-(SP)                      ; argument: the address of the rectangle
        MOVE.L    $C(SP),-(SP)                  ; argument: the icon
        BSR.W     PLOTICNN
        ADDA.W    #$C,SP                        ; removes the rectangle and the icon
        RTS
