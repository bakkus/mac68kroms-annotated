; DrawBeepScreen.s
; Draws the gray screen with its black corners, and the arrow
; $00027C-$0002CA
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; DrawBeepScreen                                                                            $00027C
;
; Draws the gray screen with its black corners, and the arrow. It draws the corners first, with a
; border of 3 pixels around the screen rectangle. Only the corners of this border are on the screen.
; The gray area does not touch them. Apple's source says that the corners thus do not flicker. The
; GrafPort is a color port.
;
; In:    A5.L  the end of free memory for the QuickDraw globals
;        A6.L  $200 bytes above free memory for the port
; Out:   none
; Uses:  D0-D2, A0-A2
; Apple: OS/StartMgr/StartInit.a:3467-3516
;---------------------------------------------------------------------------------------------------
DrawBeepScreen:
        PEA       -4(A5)
        _InitGraf
        PEA       MyPortA6(A6)                  ; the port of the boot
        _OpenCPort
        MOVEA.L   GrafGlobals(A5),A2            ; A2 = the QuickDraw globals
        PEA       arrow(A2)
        _SetCursor
        LEA       screenBits+bounds(A2),A0
        MOVE.L    A0,-(SP)                      ; for FillRoundRect at the end
        LEA       TempRect,A1
        MOVE.L    A1,-(SP)                      ; for FrameRoundRect
        MOVE.L    A1,-(SP)                      ; for InsetRect
        MOVE.L    (A0)+,(A1)+                   ; TempRect = the screen
        MOVE.L    (A0),(A1)
        MOVE.L    #$FFFDFFFD,-(SP)              ; -3 and -3: 3 pixels larger on each side
        _InsetRect
        MOVE.L    #$30003,-(SP)
        _PenSize
        MOVE.L    #$160016,-(SP)                ; the size of the corners: 16 + 2 * 3 pixels
        _FrameRoundRect                         ; the black corners
        _PenNormal
        MOVE.L    #$100010,-(SP)                ; corners of 16 pixels
        PEA       gray(A2)
        _FillRoundRect                          ; the rectangle is on the stack from $000294
        RTS
