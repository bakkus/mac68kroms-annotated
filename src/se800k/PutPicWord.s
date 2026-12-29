; PutPicWord.s
; Adds a word to the open picture
;
; The start of StdComment.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PutPicWord
;
; Adds a word to the open picture.
;
; PROCEDURE PutPicWord(data: INTEGER)
;
; In:    4(SP).W  the word
;        (A5).L   address of the QuickDraw globals
; Out:   none
; Uses:  D0, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:2543-2554
;---------------------------------------------------------------------------------------------------
PutPicWord:
        PEA       4(SP)                         ; the argument on the stack is the data
        MOVE.W    #2,-(SP)
        JSR       PutPicData(PC)
        MOVEA.L   (SP)+,A0
        TST.W     (SP)+                         ; remove the argument
        JMP       (A0)
