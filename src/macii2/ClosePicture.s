; ClosePicture.s
; Ends the record of a picture
; $01FBF8-$01FC60
;
; The start of StdComment.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; ClosePicture                                                                              $01FBF8
;
; Ends the record of a picture. It adds the end opcode, releases the memory that is not used, and
; calls ShowPen. For a picture of version 2 it also releases the 3 patterns of the picSave
; record. Without an open picture, it does nothing.
;
; PROCEDURE ClosePicture
;
; In:    (A5).L  address of the QuickDraw globals
; Out:   none
; Uses:  D0, D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Pictures.a:799-849
;---------------------------------------------------------------------------------------------------
ClosePicture:
        MOVEM.L   D6-D7/A3,-(SP)
        MOVEA.L   (A5),A3
        MOVEA.L   (A3),A3                       ; thePort
        MOVE.L    picSave(A3),D7
        BEQ.S     ClosePicture.GOHOME           ; no open picture
        MOVE.W    #opEndPic,-(SP)
        JSR       PUTPICOP(PC)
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
        MOVEA.L   (A0),A0
        CMPI.W    #pictVersion,picVersion(A0)
        BEQ.S     ClosePicture.NOPP             ; version 1 has no color patterns
        LEA       picFillPP(A0),A0
        MOVE.L    (A0)+,-(SP)                   ; picFillPP
        MOVE.L    (A0)+,-(SP)                   ; picPnPP
        MOVE.L    (A0)+,-(SP)                   ; picBkPP
        JSR       ([$1620.W,ZA0,ZA0.W])         ; _DisposPixPat, with picBkPP
        JSR       ([$1620.W,ZA0,ZA0.W])         ; _DisposPixPat, with picPnPP
        JSR       ([$1620.W,ZA0,ZA0.W])         ; _DisposPixPat, with picFillPP
ClosePicture.NOPP:
        MOVEA.L   D7,A0                         ; the picSave record
        _DisposHandle
        CLR.L     picSave(A3)
        JSR       ([$105C.W,ZA0,ZA0.W])         ; _ShowPen
ClosePicture.GOHOME:
        MOVEM.L   (SP)+,D6-D7/A3
        RTS
