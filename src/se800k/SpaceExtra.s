; SpaceExtra.s
; Sets the extra width of each space character. DrawString and DrawText
;
; The start of StdText.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SpaceExtra
;
; Sets the width that the Font Manager adds to each space character in the current port.
;
; In:    4(SP).L  the width in pixels, a Fixed number
;        (A5).L   address of the QuickDraw globals
; Out:   none. The routine removes the argument
; Uses:  A0
; Apple: QuickDraw 1984: Text.a:318-328
;---------------------------------------------------------------------------------------------------
SpaceExtra:
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        MOVE.L    4(SP),spExtra(A0)
        BRA.S     SHARE_SpaceExtra

;---------------------------------------------------------------------------------------------------
; DrawString
;
; Draws a Pascal string at the pen.
;
; In:    4(SP).L  the address of the string
; Out:   none. The routine removes the argument
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Text.a:333-342
;---------------------------------------------------------------------------------------------------
DrawString:
        MOVEA.L   4(SP),A0
        CLR.W     D0
        MOVE.B    (A0)+,D0                      ; the length byte
        MOVE.W    D0,-(SP)
        MOVE.L    A0,-(SP)
        JSR       CallText(PC)
        BRA.S     SHARE_SpaceExtra

;---------------------------------------------------------------------------------------------------
; DrawText
;
; Draws some characters of a text at the pen.
;
; In:    4(SP).W  the number of characters
;        6(SP).W  the offset of the first character, from -32768 to 32767
;        8(SP).L  the address of the text
; Out:   none. The routine removes the arguments
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Text.a:347-357
;---------------------------------------------------------------------------------------------------
DrawText:
        MOVEA.L   8(SP),A0
        ADDA.W    6(SP),A0
        MOVE.W    4(SP),-(SP)
        MOVE.L    A0,-(SP)
        JSR       CallText(PC)
        MOVE.L    (SP)+,(SP)                    ; remove 4 of the 8 bytes of arguments
SHARE_SpaceExtra:
        MOVE.L    (SP)+,(SP)
        RTS
