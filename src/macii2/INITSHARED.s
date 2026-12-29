; INITSHARED.s
; Makes a port the current one, and fills the fields that the 2 types of port share
; $01E634-$01E692
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; INITSHARED                                                                                $01E634
;
; Makes a port the current one, and gives a start value to the fields that are at the same place in
; an old port and in a color port. The port covers the full main screen. Its clip region has no
; limit, and its pen is 1 pixel at (0,0).
;
; In:    A2.L  the port, with its 2 regions
;        A5.L  address of the pointer to the QuickDraw globals
; Out:   the port
;        thePort  this port
; Uses:  D0, A0, A1
; Apple: QuickDraw/GrafAsm.a:510-561
;---------------------------------------------------------------------------------------------------
INITSHARED:
        MOVEA.L   GrafGlobals(A5),A0
        MOVE.L    A2,thePort(A0)                ; the current port
        CLR.W     device(A2)                    ; 0 = the screen
        LEA       screenBits+bounds(A0),A0
        LEA       portRect(A2),A1               ; portRect = the bounds of the screen
        MOVE.L    (A0),(A1)+
        MOVE.L    4(A0),(A1)+
        MOVE.L    (A1)+,-(SP)                   ; visRgn, the next field
        MOVE.L    A0,-(SP)
        JSR       ([$117C.W,ZA0,ZA0.W])         ; _RectRgn: visRgn = the same rectangle
        MOVEA.L   GrafGlobals(A5),A0
        MOVE.L    wideOpen(A0),-(SP)
        MOVE.L    clipRgn(A2),-(SP)
        JSR       ([$1170.W,ZA0,ZA0.W])         ; _CopyRgn: clipRgn = all coordinates
        LEA       pnLoc(A2),A1                  ; (0,0)
        CLR.L     (A1)+
        MOVE.L    #$10001,(A1)+                 ; pnSize = 1 pixel
        MOVE.W    #patCopy,(A1)+                ; pnMode
        LEA       pnVis(A2),A1                  ; 0 = the pen is visible
        CLR.W     (A1)+
        CLR.L     (A1)+                         ; txFont, txFace and the byte after it
        MOVE.W    #srcOr,(A1)+                  ; txMode
        CLR.W     (A1)+                         ; txSize: 0 = the usual size
        CLR.L     (A1)+                         ; spExtra
        LEA       colrBit(A2),A1                ; colrBit and patStretch
        CLR.L     (A1)+
        CLR.L     (A1)+                         ; picSave: no picture is open
        CLR.L     (A1)+                         ; rgnSave: no region is open
        CLR.L     (A1)+                         ; polySave: no polygon is open
        CLR.L     (A1)+                         ; grafProcs: the standard routines
        RTS
