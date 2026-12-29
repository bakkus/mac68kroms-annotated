; KillPicture.s
; Releases the memory of a picture
;
; The start of StdComment.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; KillPicture
;
; Releases the memory of a picture.
;
; PROCEDURE KillPicture(myPicture: PicHandle)
;
; In:    4(SP).L  the picture
; Out:   none
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Pictures.m.a:470-478
;---------------------------------------------------------------------------------------------------
KillPicture:
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0                      ; the picture
        _DisposHandle
        JMP       (A1)
