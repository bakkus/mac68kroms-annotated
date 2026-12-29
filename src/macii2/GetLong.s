; GetLong.s
; Reads the next long of the picture
; $0207B2-$0207C2
;
; The start of StdComment.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GetLong                                                                                   $0207B2
;
; Reads the next long of the picture.
;
; In:    (A5).L  address of the QuickDraw globals
; Out:   D0.L    the long
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:161-168
;---------------------------------------------------------------------------------------------------
GetLong:
        CLR.L     -(SP)                         ; room for the long
        MOVE.L    SP,-(SP)                      ; its address
        MOVE.W    #4,-(SP)
        JSR       GetPicData(PC)
        MOVE.L    (SP)+,D0
        RTS
