; PutPicRect.s
; Adds an opcode and a rectangle to the open picture
; $020840-$020884
;
; The start of StdComment.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; PutPicRect                                                                                $020840
;
; Adds an opcode and a rectangle to the open picture. If the rectangle is the same as the last one,
; it adds only the opcode + 8.
;
; PROCEDURE PutPicRect(opCode: Byte; r: Rect)
;
; In:    8(SP).B  the opcode
;        4(SP).L  address of the rectangle
;        (A5).L   address of the QuickDraw globals. The port must have an open picture
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Map:   PUTPICRECT
; Apple: QuickDraw/Pictures.a:3141-3177
;---------------------------------------------------------------------------------------------------
PutPicRect:
        MOVEA.L   (SP)+,A0
        MOVEA.L   (SP)+,A1
        MOVEQ     #0,D0
        MOVE.B    (SP)+,D0                      ; the opcode
        MOVE.L    A0,-(SP)
        MOVE.L    (A1),D2
        MOVE.L    botRight(A1),D1
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; thePort
        MOVEA.L   picSave(A0),A0
        MOVEA.L   (A0),A0
        CMP.L     picTheRect(A0),D2
        BNE.S     PutPicRect.notSame
        CMP.L     picTheRect+4(A0),D1
        BNE.S     PutPicRect.notSame
        ADDQ.W    #8,D0                         ; the same rectangle
        JMP       DPUTPICOP(PC)                 ; it returns to our caller
PutPicRect.notSame:
        MOVE.L    D2,picTheRect(A0)
        MOVE.L    D1,picTheRect+4(A0)
        ; Push the arguments of PutPicData first. DPUTPICOP does not touch them, and they are ready
        ; for the second call.
        MOVE.L    A1,-(SP)
        MOVE.W    #8,-(SP)
        JSR       DPUTPICOP(PC)
        JSR       PutPicData(PC)                ; the 8 bytes of the rectangle
        RTS
