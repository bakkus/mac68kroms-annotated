; GetPixel.s
; Tells if a pixel of the current port is black
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GetPixel
;
; Tells if a pixel of the current port is black. It reads the bit from the bitmap, and hides the
; cursor for that time. It does not compare the point with the bounds: if the point is not in the
; bitmap, the result is a bit of other memory.
;
; In:    4(SP).W  the vertical coordinate, local
;        6(SP).W  the horizontal coordinate, local
;        (A5).L   address of the QuickDraw globals
; Out:   (SP).B  1 = black, 0 = white
; Uses:  D0-D2, A1
; Apple: QuickDraw/Classic/Util.m.a:524-553
;---------------------------------------------------------------------------------------------------
GetPixel:
        JSR       HideCursor(PC)
        MOVE.L    (SP)+,D2                      ; the return address
        MOVEA.L   GrafGlobals(A5),A1
        MOVEA.L   thePort(A1),A1
        MOVE.W    (SP)+,D0
        SUB.W     portBits+bounds+top(A1),D0
        MOVE.W    (SP)+,D1
        SUB.W     portBits+bounds+left(A1),D1
        MULU.W    portBits+rowBytes(A1),D0      ; the offset of the row
        MOVEA.L   portBits+baseAddr(A1),A1
        ADDA.L    D0,A1
        MOVE.W    D1,D0
        NOT.W     D0                            ; as in SHARE: pixel 0 is bit 7
        LSR.W     #3,D1                         ; the byte in the row
        BTST      D0,0(A1,D1.W)
        SNE       (SP)
        NEG.B     (SP)                          ; -1 becomes 1, the TRUE of Pascal
        MOVE.L    D2,-(SP)
        JMP       ShowCursor(PC)                ; ShowCursor returns to the caller
