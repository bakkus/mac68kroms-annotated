; GetUByte.s
; Reads one byte of the picture as a number from 0 to 255
; $020790-$0207A2
;
; The start of StdComment.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GetUByte                                                                                  $020790
;
; Reads one byte of the picture as a number from 0 to 255.
;
; In:    (A5).L  address of the QuickDraw globals
; Out:   D0.W    the byte, without a sign
; Uses:  D0, D1, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:117-125
;---------------------------------------------------------------------------------------------------
GetUByte:
        CLR.B     -(SP)                         ; room for the byte. A byte on the stack uses 2 bytes
        MOVE.L    SP,-(SP)                      ; its address
        MOVE.W    #1,-(SP)
        JSR       GetPicData(PC)
        CLR.W     D0                            ; clear the high byte
        MOVE.B    (SP)+,D0
        RTS
