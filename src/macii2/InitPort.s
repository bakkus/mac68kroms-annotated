; InitPort.s
; Gives each field of an old port its start value, and makes the port the current one
; $01E5EA-$01E634
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitPort                                                                                  $01E5EA
;
; Gives each field of an old port its start value, and makes the port the current one. The port
; draws on the main screen: its bitmap is screenBits. The regions of the port must already exist.
;
; The address and the rowBytes are a copy of screenBits, thus they are those of the time of
; InitGraf. If the depth of the screen changes later, the copy does not change.
;
; In:    4(SP).L  the port
;        (A5).L   address of the QuickDraw globals
; Out:   the port. The routine removes the argument
; Uses:  D0, A0, A1
; Apple: QuickDraw/GrafAsm.a:459-507
;---------------------------------------------------------------------------------------------------
InitPort:
        MOVE.L    A2,-(SP)
        MOVEA.L   8(SP),A2                      ; A2 = the port
        MOVEA.L   GrafGlobals(A5),A0
        LEA       screenBits(A0),A0
        LEA       portBits(A2),A1
        MOVE.L    (A0)+,(A1)+                   ; portBits: baseAddr
        MOVE.W    (A0)+,(A1)+                   ; rowBytes
        MOVE.L    (A0),(A1)+                    ; bounds, top and left
        MOVE.L    botRight(A0),(A1)+            ; bounds, bottom and right
        JSR       INITSHARED(PC)                ; the fields that a color port has too
        ; The patterns and the colors have a different form in a color port. Thus INITSHARED does
        ; not set them.
        LEA       bkPat(A2),A1
        CLR.L     (A1)+                         ; bkPat = white
        CLR.L     (A1)+
        MOVEQ     #-1,D0
        MOVE.L    D0,(A1)+                      ; fillPat = black
        MOVE.L    D0,(A1)+
        LEA       pnPat(A2),A1
        MOVE.L    D0,(A1)+                      ; pnPat = black
        MOVE.L    D0,(A1)+
        LEA       fgColor(A2),A1
        MOVE.L    #blackColor,(A1)+
        MOVE.L    #whiteColor,(A1)+             ; bkColor
        MOVEA.L   (SP)+,A2
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS
