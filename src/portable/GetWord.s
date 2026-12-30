; GetWord.s
; Reads the next word of the picture
; $02542E-$02543E
;
; The start of GetUByte.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GetWord                                                                                   $02542E
;
; Reads the next word of the picture.
;
; In:    (A5).L  address of the QuickDraw globals
; Out:   D0.W    the word
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:147-154
;---------------------------------------------------------------------------------------------------
GetWord:
        CLR.W     -(SP)                         ; room for the word
        MOVE.L    SP,-(SP)                      ; its address
        MOVE.W    #2,-(SP)
        JSR       GETPICDATA(PC)
        MOVE.W    (SP)+,D0
        RTS
