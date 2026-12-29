; GetWord.s
; Reads the next word of the picture
; $0207A2-$0207B2
;
; The start of StdComment.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GetWord                                                                                   $0207A2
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
        JSR       GetPicData(PC)
        MOVE.W    (SP)+,D0
        RTS
