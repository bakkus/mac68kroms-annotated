; ERASEMYICON.s
; Fills the place of the icon in the middle of the screen with the gray of the desktop
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; ERASEMYICON
;
; Fills the place of the icon in the middle of the screen with the gray of the desktop.
;
; In:    A5.L  the QuickDraw globals, with an open port
; Out:   none
; Uses:  none
;---------------------------------------------------------------------------------------------------
ERASEMYICON:
        MOVEM.L   D0-D2/A0-A1,-(SP)
        BSR.W     PSHICNRECT                    ; the rectangle of the icon is on the stack now
        MOVE.L    SP,-(SP)                      ; argument: the address of the rectangle
        MOVEA.L   (A5),A0                       ; A0 = the address of thePort
        PEA       gray(A0)                      ; argument: the gray pattern
        _FillRect
        ADDQ.W    #8,SP                         ; removes the rectangle
        MOVEM.L   (SP)+,D0-D2/A0-A1
        RTS
