; ClosePicture.s
; Ends the record of a picture
;
; The start of StdComment.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; ClosePicture
;
; Ends the record of a picture. It adds the end opcode, releases the memory that is not used, and
; calls ShowPen. Without an open picture, it does nothing.
;
; PROCEDURE ClosePicture
;
; In:    (A5).L  address of the QuickDraw globals
; Out:   none
; Uses:  D0, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Classic/Pictures.m.a:439-466
;---------------------------------------------------------------------------------------------------
ClosePicture:
        MOVEM.L   D6-D7/A3,-(SP)
        MOVEA.L   (A5),A3
        MOVEA.L   (A3),A3                       ; thePort
        MOVE.L    picSave(A3),D7
        BEQ.S     ClosePicture.GOHOME           ; no open picture
        ST        -(SP)                         ; $FF = end of the picture
        JSR       PutPicByte(PC)
        MOVEA.L   D7,A0
        MOVEA.L   (A0),A0                       ; the picSave record
        MOVE.L    picClipRgn(A0),D6
        MOVE.L    picIndex(A0),D0
        BEQ.S     ClosePicture.OVERFLO          ; the memory was full: the picture has 10 bytes already
        MOVEA.L   (A0),A0                       ; thePic
        _SetHandleSize                          ; D0 = the true size
ClosePicture.OVERFLO:
        MOVEA.L   D6,A0                         ; release the clip region of the start
        _DisposHandle
        MOVEA.L   D7,A0                         ; the picSave record
        _DisposHandle
        CLR.L     picSave(A3)
        JSR       ShowPen(PC)                   ; OpenPicture called HidePen
ClosePicture.GOHOME:
        MOVEM.L   (SP)+,D6-D7/A3
        RTS
