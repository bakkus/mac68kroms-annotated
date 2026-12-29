; InitPort.s
; Gives all fields of a port their standard values and makes it the current port
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitPort
;
; Gives all fields of a port their standard values and makes it the current port. The port has the
; full screen. Its 2 regions must exist.
;
; In:    4(SP).L  the address of the GrafPort record
;        (A5).L   address of the QuickDraw globals
; Out:   none. The routine removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/GrafAsm.m.a:190-246
;---------------------------------------------------------------------------------------------------
InitPort:
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   4(SP),A1
        MOVE.L    A1,(A0)
        CLR.W     (A1)+                         ; device
        ; The bitmap of the port is the screen, and portRect is the full screen.
        LEA       screenBits(A0),A0
        MOVE.L    (A0)+,(A1)+                   ; portBits: baseAddr
        MOVE.W    (A0)+,(A1)+                   ; rowBytes
        MOVE.L    (A0),(A1)+                    ; bounds, top and left
        MOVE.L    botRight(A0),(A1)+            ; bounds, bottom and right
        MOVE.L    (A0),(A1)+                    ; portRect = the same rectangle
        MOVE.L    botRight(A0),(A1)+
        ; visRgn = the full screen.
        MOVE.L    (A1)+,-(SP)                   ; visRgn
        MOVE.L    A0,-(SP)
        JSR       RectRgn(PC)
        ; clipRgn = all coordinates.
        MOVEA.L   4(SP),A1                      ; the port, RectRgn changed A1
        MOVEA.L   GrafGlobals(A5),A0
        MOVE.L    wideOpen(A0),-(SP)
        MOVE.L    clipRgn(A1),-(SP)
        JSR       CopyRgn(PC)
        ; The other fields, in the sequence of the record.
        MOVEA.L   4(SP),A1
        LEA       bkPat(A1),A1
        CLR.L     (A1)+                         ; bkPat = white
        CLR.L     (A1)+
        MOVEQ     #-1,D0
        MOVE.L    D0,(A1)+                      ; fillPat = black
        MOVE.L    D0,(A1)+
        CLR.L     (A1)+                         ; pnLoc = 0,0
        MOVE.L    #$10001,(A1)+                 ; pnSize = 1,1
        MOVE.W    #patCopy,(A1)+                ; pnMode
        MOVE.L    D0,(A1)+                      ; pnPat = black
        MOVE.L    D0,(A1)+
        CLR.W     (A1)+                         ; pnVis = 0: the pen is visible
        CLR.L     (A1)+                         ; txFont and txFace = 0
        MOVE.W    #srcOr,(A1)+                  ; txMode
        CLR.W     (A1)+                         ; txSize = 0: the standard size
        CLR.L     (A1)+                         ; spExtra = 0
        MOVE.L    #blackColor,(A1)+             ; fgColor
        MOVE.L    #whiteColor,(A1)+             ; bkColor
        CLR.L     (A1)+                         ; colrBit and patStretch = 0
        CLR.L     (A1)+                         ; picSave: no picture is open
        CLR.L     (A1)+                         ; rgnSave: no region is open
        CLR.L     (A1)+                         ; polySave: no polygon is open
        CLR.L     (A1)+                         ; grafProcs: use the standard routines
        MOVE.L    (SP)+,(SP)
        RTS
