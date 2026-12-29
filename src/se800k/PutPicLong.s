; PutPicLong.s
; Adds a long to the open picture
;
; The start of StdComment.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PutPicLong
;
; Adds a long to the open picture.
;
; PROCEDURE PutPicLong(data: LONGINT)
;
; In:    4(SP).L  the long
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:2558-2568
;---------------------------------------------------------------------------------------------------
PutPicLong:
        PEA       4(SP)                         ; the argument on the stack is the data
        MOVE.W    #4,-(SP)
        JSR       PutPicData(PC)
        MOVE.L    (SP)+,(SP)                    ; remove the argument
        RTS
