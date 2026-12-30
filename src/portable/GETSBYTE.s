; GETSBYTE.s
; Reads one byte of the picture as a number from -128 to 127
; $02541C-$02542E
;
; The start of GetUByte.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GETSBYTE                                                                                  $02541C
;
; Reads one byte of the picture as a number from -128 to 127.
;
; In:    (A5).L  address of the QuickDraw globals
; Out:   D0.W    the byte, with its sign
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:132-140
;---------------------------------------------------------------------------------------------------
GETSBYTE:
        CLR.B     -(SP)                         ; room for the byte
        MOVE.L    SP,-(SP)                      ; its address
        MOVE.W    #1,-(SP)
        JSR       GETPICDATA(PC)
        MOVE.B    (SP)+,D0
        EXT.W     D0                            ; give the word the sign of the byte
        RTS
