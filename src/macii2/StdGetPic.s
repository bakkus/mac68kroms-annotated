; StdGetPic.s
; The standard routine that reads data from a picture
;
; The start of StdComment.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; StdGetPic
;
; The standard routine that reads data from a picture. It copies the next bytes of the picture that
; DrawPicture plays. It does not move the read position: GetPicData does that after the call, for
; this routine and for a routine of a program too. It does not compare the position with the end of
; the picture.
;
; PROCEDURE StdGetPic(dataPtr: Ptr; byteCount: INTEGER)
;
; In:    6(SP).L  dataPtr, where the bytes go
;        4(SP).W  byteCount, no sign
;        (A5).L   address of the QuickDraw globals. playPic is the picture, playIndex is the read
;                 position
; Out:   none. The routine removes the arguments
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Pictures.a:240-257
;---------------------------------------------------------------------------------------------------
StdGetPic:
        MOVEA.L   (SP)+,A0
        MOVE.W    (SP)+,D1                      ; byteCount
        MOVEA.L   (SP)+,A1                      ; dataPtr
        MOVE.L    A0,-(SP)                      ; only the return address stays
        MOVEA.L   (A5),A0                       ; the QuickDraw globals
        MOVE.L    playIndex(A0),D0              ; the read position
        MOVEA.L   playPic(A0),A0
        MOVEA.L   (A0),A0
        ADDA.L    D0,A0                         ; the first byte to copy
        BRA.S     StdGetPic.START
StdGetPic.NXTBYTE:
        MOVE.B    (A0)+,(A1)+
StdGetPic.START:
        DBF       D1,StdGetPic.NXTBYTE          ; count the bytes
        RTS
